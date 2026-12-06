from core.settings.common import *  # noqa
import os

DEBUG = True
ADMIN_ENABLED = True
# ローカルでは、お問い合わせ・顧客ポータルの API とテストを動かせるように開けておく
WORK_INTAKE_ENABLED = os.environ.get('WORK_INTAKE_ENABLED', 'true').strip().lower() in ('1', 'true', 'yes')
SECRET_KEY = os.environ.get('SECRET_KEY', 'dev-insecure-secret-key-for-local-only')

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': os.environ.get('RDS_DB_NAME', 'muybiendb'),
        'USER': os.environ.get('RDS_USERNAME', 'postgres'),
        'PASSWORD': os.environ.get('RDS_PASSWORD', 'password'),
        'HOST': os.environ.get('RDS_HOSTNAME', 'myapp-db'),
        'PORT': os.environ.get('RDS_PORT', '5432'),
    }
}

CORS_ALLOWED_ORIGINS = [
    'http://localhost:5173',
    'http://localhost:8080',
]
CORS_ALLOW_CREDENTIALS = True
