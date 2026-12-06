from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.urls import path, include

urlpatterns = [
    path('v1/api/', include('lab.urls')),
    path('v1/api/', include('content.urls')),
]

# 仕事の受付（お問い合わせ・顧客ポータル）の API。閉じている間は URL ごと出さない（404）
if settings.WORK_INTAKE_ENABLED:
    urlpatterns += [
        path('v1/api/', include('contact.urls')),
        path('v1/api/', include('portal.urls')),
    ]

if settings.ADMIN_ENABLED:
    urlpatterns.append(path('admin/', admin.site.urls))

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
