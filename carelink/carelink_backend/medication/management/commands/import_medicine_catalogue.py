# ==================================================
# MANAGEMENT COMMAND: import_medicine_catalogue
# PURPOSE: Loads the Bangladesh medicine CSV into the CatalogueMedicine table
#          (the fallback catalogue). Run once; safe to run again (existing rows
#          are updated by brand_id, never duplicated).
#
# USAGE:   python manage.py import_medicine_catalogue data/bd_medicines.csv
#
# DATA:    Hugging Face dataset "Mahadih534/all-Bangladeshi-medicines"
#          (CC BY 2.0, originally collected from medex.com.bd).
#          Expected CSV columns: brand id, brand name, type, dosage form,
#          generic, strength, manufacturer  (other columns are ignored).
# ==================================================

import csv
from pathlib import Path

from django.core.management.base import BaseCommand, CommandError

from medication.models import CatalogueMedicine

REQUIRED_COLUMNS = {"brand id", "brand name", "type", "dosage form", "generic", "strength", "manufacturer"}
BATCH_SIZE = 1000
EMPTY_VALUES = {"", "null", "none", "nan"}


def clean_value(value, max_length):
    """Trims a CSV cell; treats "null"/"nan"/empty as blank; cuts to the column length."""
    text = (value or "").strip()
    return "" if text.lower() in EMPTY_VALUES else text[:max_length]


class Command(BaseCommand):
    help = "Import the Bangladesh medicine list (CSV) into the local catalogue table."

    def add_arguments(self, parser):
        parser.add_argument("csv_path", help="Path to the CSV file, e.g. data/bd_medicines.csv")

    def handle(self, *args, **options):
        # SECTION 1: Open the file and check its columns
        csv_path = Path(options["csv_path"])
        if not csv_path.exists():
            raise CommandError(f"File not found: {csv_path}")

        with csv_path.open(newline="", encoding="utf-8-sig") as csv_file:
            reader = csv.DictReader(csv_file)
            missing = REQUIRED_COLUMNS - set(reader.fieldnames or [])
            if missing:
                raise CommandError(f"CSV is missing columns: {', '.join(sorted(missing))}")

            # SECTION 2: Read rows in batches and save each batch
            batch, imported, skipped = [], 0, 0
            for row in reader:
                medicine = self.row_to_medicine(row)
                if medicine is None:
                    skipped += 1
                    continue
                batch.append(medicine)
                if len(batch) == BATCH_SIZE:
                    imported += self.save_batch(batch)
                    batch = []
            imported += self.save_batch(batch)

        # SECTION 3: Report
        total = CatalogueMedicine.objects.count()
        self.stdout.write(self.style.SUCCESS(
            f"Imported/updated {imported} medicines, skipped {skipped} invalid rows. Table now has {total} rows."
        ))

    def row_to_medicine(self, row):
        """Turns one CSV row into an (unsaved) CatalogueMedicine, or None if the row is unusable."""
        brand_name = clean_value(row["brand name"], 120)
        try:
            brand_id = int(clean_value(row["brand id"], 20).replace(",", ""))
        except ValueError:
            return None
        if not brand_name or brand_id <= 0:
            return None
        return CatalogueMedicine(
            brand_id=brand_id,
            brand_name=brand_name,
            generic=clean_value(row["generic"], 255),
            strength=clean_value(row["strength"], 60),
            dosage_form=clean_value(row["dosage form"], 60),
            manufacturer=clean_value(row["manufacturer"], 120),
            medicine_type=clean_value(row["type"], 20),
        )

    def save_batch(self, batch):
        """
        INSERT the batch; if a brand_id already exists, UPDATE that row instead
        (PostgreSQL "INSERT ... ON CONFLICT DO UPDATE").
        """
        if not batch:
            return 0
        # PostgreSQL can't update the same row twice in one statement, so keep
        # only the last row for each brand_id within this batch.
        batch = list({medicine.brand_id: medicine for medicine in batch}.values())
        CatalogueMedicine.objects.bulk_create(
            batch,
            update_conflicts=True,
            unique_fields=["brand_id"],
            update_fields=["brand_name", "generic", "strength", "dosage_form", "manufacturer", "medicine_type"],
        )
        return len(batch)
