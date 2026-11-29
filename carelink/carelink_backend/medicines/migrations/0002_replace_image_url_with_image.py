from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        ("medicines", "0001_initial"),
    ]

    operations = [
        migrations.RemoveField(model_name="medicine", name="image_url"),
        migrations.AddField(
            model_name="medicine",
            name="image",
            field=models.ImageField(blank=True, upload_to="medicine"),
        ),
    ]
