from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion

class Migration(migrations.Migration):
    dependencies = [('patients', '0003_profile_hub'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]
    operations = [
        migrations.AddField(model_name='accountsession', name='parent_session', field=models.ForeignKey(blank=True, null=True, on_delete=django.db.models.deletion.CASCADE, related_name='dependent_sessions', to='patients.accountsession')),
        migrations.AddField(model_name='familymember', name='patient', field=models.OneToOneField(blank=True, null=True, on_delete=django.db.models.deletion.PROTECT, related_name='managed_family_profile', to=settings.AUTH_USER_MODEL)),
    ]
