import os
import sys
import shutil
import firebase_admin
from firebase_admin import credentials, storage

APK_DIR = r'build\app\outputs\flutter-apk'
UNIVERSAL_CANDIDATES = [
    os.path.join(APK_DIR, 'app-directota-release.apk'),
    os.path.join(APK_DIR, 'app-directOta-release.apk'),
    os.path.join(APK_DIR, 'app-release.apk'),
]
ROOT_APK = 'alerta_desaparecidos_release.apk'

SPLIT_ABI_FILES = {
    'arm64-v8a': [
        'app-arm64-v8a-directota-release.apk',
        'app-arm64-v8a-directOta-release.apk',
        'app-arm64-v8a-release.apk',
    ],
    'armeabi-v7a': [
        'app-armeabi-v7a-directota-release.apk',
        'app-armeabi-v7a-directOta-release.apk',
        'app-armeabi-v7a-release.apk',
    ],
    'x86_64': [
        'app-x86_64-directota-release.apk',
        'app-x86_64-directOta-release.apk',
        'app-x86_64-release.apk',
    ],
}

BUCKET_NAME = 'alerta-desaparecidos-pnp.firebasestorage.app'

universal_path = next((p for p in UNIVERSAL_CANDIDATES if os.path.exists(p)), None)
if universal_path:
    shutil.copyfile(universal_path, ROOT_APK)
    print(f"Copied {universal_path} -> {ROOT_APK}")

if not os.path.exists(ROOT_APK):
    print("Universal APK not found!")
    sys.exit(1)

cred = credentials.Certificate('serviceAccountKey.json')
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred, {'storageBucket': BUCKET_NAME})

bucket = storage.bucket()


def upload_apk(local_path: str, remote_blob_name: str) -> str:
    size_mb = os.path.getsize(local_path) / (1024 * 1024)
    print(f"Uploading {local_path} ({size_mb:.2f} MB) -> {remote_blob_name}...")
    blob = bucket.blob(remote_blob_name)
    blob.chunk_size = 4 * 1024 * 1024  # 4 MB chunks para subida resumible estable
    blob.cache_control = 'no-cache, max-age=0, must-revalidate'
    blob.upload_from_filename(
        local_path,
        content_type='application/vnd.android.package-archive',
        timeout=300,
    )
    blob.make_public()
    url = f"https://storage.googleapis.com/{BUCKET_NAME}/{remote_blob_name}"
    print(f"  OK -> {url}")
    return url


upload_apk(ROOT_APK, "apks/alerta_desaparecidos_oficial.apk")

for abi, candidates in SPLIT_ABI_FILES.items():
    abi_path = next(
        (os.path.join(APK_DIR, c) for c in candidates if os.path.exists(os.path.join(APK_DIR, c))),
        None,
    )
    if abi_path:
        upload_apk(abi_path, f"apks/alerta_desaparecidos_{abi}.apk")

print("All APK uploads completed cleanly!")
