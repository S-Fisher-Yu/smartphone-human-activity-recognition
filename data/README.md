# Data

This project uses the **Human Activity Recognition Using Smartphones** dataset
from the UCI Machine Learning Repository.

## Source and attribution

Use the following canonical source and citation:

- Dataset page: <https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones>
- DOI: <https://doi.org/10.24432/C54S4K>
- Licence: [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/)
- Direct archive: <https://archive.ics.uci.edu/ml/machine-learning-databases/00240/UCI%20HAR%20Dataset.zip>
- Creators: Jorge L. Reyes-Ortiz, Davide Anguita, Alessandro Ghio, and Luca Oneto

Suggested attribution:

> Reyes-Ortiz, J. L., Anguita, D., Ghio, A., and Oneto, L. (2012). Human
> Activity Recognition Using Smartphones [Dataset]. UCI Machine Learning
> Repository. https://doi.org/10.24432/C54S4K

The repository's MIT License covers only its original software and
documentation. It does not replace the dataset's CC BY 4.0 licence.

## Download and validation

Download and validate the fixed official archive from the repository root:

```powershell
Rscript scripts/download_data.R
```

To run the complete project, including data retrieval when required:

```powershell
Rscript scripts/run_all.R --download-data --render
```

The full-flow command reuses existing data when the extracted files pass the
expected contracts. Otherwise, `--download-data` retrieves the approximately
58 MB archive through a temporary `.part` file. The download script restricts
retrieval to the fixed UCI HTTPS source, validates ZIP entry paths, checks any
previously recorded SHA-256 digest, and verifies dimensions, feature names,
classes, missingness, and the official participant-disjoint split. Retrieval
metadata are written to `artifacts/manifests/data_manifest.csv`.

## Local data policy

Downloaded data use Git-ignored paths:

- `data/raw/` contains the official ZIP archive.
- `data/extracted/` contains the extracted UCI files.

Do not commit the archive, extracted files, private merged historical data, or another
raw copy of the dataset. Versioned repository outputs are limited to source
metadata, reproducible scripts, compact result tables, audits, and derived
figures reviewed for public use.
