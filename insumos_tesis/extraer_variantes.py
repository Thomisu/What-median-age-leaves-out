"""Regenera variantes_2050_2100.csv a partir del archivo oficial WPP 2024."""
import argparse
import csv
import gzip
import hashlib
import os
from pathlib import Path
import tempfile
from urllib.request import urlretrieve

URL = (
    "https://population.un.org/wpp/assets/Excel%20Files/1_Indicator%20(Standard)"
    "/CSV_FILES/WPP2024_Demographic_Indicators_OtherVariants.csv.gz"
)
SHA256 = "a860504df54877e4c19788bf6e16920d6017d021b4c149eaf8b5662674180a54"
DESTINO = Path(__file__).with_name("variantes_2050_2100.csv")
VARIANTES = {"High", "Low", "Zero migration", "Lower 80 PI", "Upper 80 PI",
             "Lower 95 PI", "Upper 95 PI"}
COLUMNAS = ["LocID", "Time", "Variant", "MedianAgePop", "TPopulation1July", "TFR", "LEx"]


def extraer(origen):
    with origen.open("rb") as archivo:
        if hashlib.file_digest(archivo, "sha256").hexdigest() != SHA256:
            raise ValueError("Verifica la revisión de la ONU: cambió la huella SHA-256 del original.")
    with gzip.open(origen, "rt", encoding="utf-8-sig", newline="") as archivo:
        filas = [r for r in csv.DictReader(archivo)
                 if r["LocTypeName"] == "Country/Area" and r["Time"] in {"2050", "2100"}
                 and r["Variant"] in VARIANTES]
    claves = {(r["LocID"], r["Time"], r["Variant"]) for r in filas}
    if len(claves) != len(filas) or len(filas) != 237 * 2 * len(VARIANTES):
        raise ValueError("La cobertura de países, años o variantes difiere de WPP 2024.")
    with tempfile.NamedTemporaryFile(dir=DESTINO.parent, mode="w", newline="",
                                     encoding="utf-8", delete=False) as salida:
        escritor = csv.DictWriter(salida, fieldnames=COLUMNAS, extrasaction="ignore",
                                  lineterminator="\n")
        escritor.writeheader()
        escritor.writerows(filas)
    os.replace(salida.name, DESTINO)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archivo", nargs="?", type=Path, help="CSV.GZ oficial ya descargado")
    args = parser.parse_args()
    if args.archivo:
        extraer(args.archivo)
    else:
        with tempfile.TemporaryDirectory() as tmp:
            origen = Path(tmp) / "WPP2024.csv.gz"
            urlretrieve(URL, origen)
            extraer(origen)
