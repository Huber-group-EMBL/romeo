# /// script
# requires-python = "==3.13.0"
# dependencies = [
#   "ome-zarr==0.19.0",
#   "ome-zarr-models==1.9.1",
#   "scikit-image==0.26.0",
#   "tifffile==2026.5.15",
#   "imagecodecs==2026.5.10",
#   "pooch==1.9.0"
# ]
# ///
import os
import shutil
import zipfile
import numpy as np
from skimage.data import human_mitosis
from skimage.filters import threshold_multiotsu
from ome_zarr import OMEZarrImage, OMEZarrLabels, OMEZarrMultiscale
from ome_zarr_models.v06.coordinate_transforms import (
    Affine,
    CoordinateSystem,
    Identity,
    Scale,
    Sequence,
    Translation,
)

# generate image
data = human_mitosis()

# generate labels
thresholds = threshold_multiotsu(data, classes=3)
blobs = np.digitize(data, bins=thresholds)

scale_factors = (2, 4, 8, 16)

# coordinate systems and the transformations to them from the intrinsic
# ("physical") one, only available from 0.6. The intrinsic coordinate system
# of the image is also linked to the one of its (nested) labels.
scale = {"type": "scale", "scale": [0.5, 0.5]}
translation = {"type": "translation", "translation": [10.0, 20.0]}
affine = {"type": "affine", "affine": [[0.0, -1.0, 100.0], [1.0, 0.0, 0.0]]}
sequence = {"type": "sequence", "transformations": [scale, translation, affine]}

coordinate_systems = [
    CoordinateSystem.model_validate(
        {
            "name": name,
            "axes": [
                {"name": "y", "type": "space", "discrete": False},
                {"name": "x", "type": "space", "discrete": False},
            ],
        }
    )
    for name in ["scale", "translation", "affine", "sequence"]
]

coordinate_transformations = tuple(
    cls.model_validate(
        {**t, "input": {"name": "physical"}, "output": {"name": t["type"]}}
    )
    for cls, t in [
        (Scale, scale),
        (Translation, translation),
        (Affine, affine),
        (Sequence, sequence),
    ]
) + (
    Identity.model_validate(
        {
            "type": "identity",
            "input": {"name": "physical"},
            "output": {"name": "physical", "path": "labels/blobs"},
        }
    ),
)

for version in ["0.4", "0.5", "0.6"]:
    path = f"inst/extdata/test_ngff_image_v{version.replace('.', '')}.ome.zarr"

    if os.path.exists(path) and os.path.isdir(path):
        shutil.rmtree(path)

    # write image
    image = OMEZarrImage(
        data,
        axes=['y', 'x']
    )

    # write labels
    label_image = OMEZarrImage(data=blobs, axes=["y", "x"], name="blobs")
    labels = OMEZarrLabels(image=label_image, scale_factors=scale_factors)

    is_v06 = version == "0.6"
    multiscales = OMEZarrMultiscale(
        image=image,
        scale_factors=scale_factors,
        method="resize",
        coordinate_transformations=coordinate_transformations if is_v06 else None,
        coordinate_systems=coordinate_systems if is_v06 else None,
        labels=labels
    )

    multiscales.to_ome_zarr(path, version=version)

    # zip files
    zip_path = f"{path}.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for root, dirs, files in os.walk(path):
            dirs.sort()
            files.sort()
            for file in files:
                full_path = os.path.join(root, file)
                rel_path = os.path.relpath(full_path, path)
                z.write(full_path, arcname=rel_path)

    shutil.rmtree(path)
