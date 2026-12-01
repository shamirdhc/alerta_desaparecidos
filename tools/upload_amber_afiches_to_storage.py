import os
import firebase_admin
from firebase_admin import credentials, firestore, storage
import urllib.parse

cred = credentials.Certificate('serviceAccountKey.json')
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred, {
        'storageBucket': 'alerta-desaparecidos-pnp.firebasestorage.app'
    })

db = firestore.client()
bucket = storage.bucket()

CASES = [
    { 'id': 'pnp_NDk1NjA4OTY_', 'code': 'NDk1NjA4OTY%3D', 'isMenor': True },
    { 'id': 'pnp_NDk1NzEyNzc_', 'code': 'NDk1NzEyNzc%3D', 'isMenor': True },
    { 'id': 'pnp_NDk2NTA1MjQ_', 'code': 'NDk2NTA1MjQ%3D', 'isMenor': True },
    { 'id': 'pnp_NDk2NjQ3NTM_', 'code': 'NDk2NjQ3NTM%3D', 'isMenor': True },
    { 'id': 'pnp_NDk2NjQxNDI_', 'code': 'NDk2NjQxNDI%3D', 'isMenor': True },
    { 'id': 'pnp_NDk2Njk1Nzg_', 'code': 'NDk2Njk1Nzg%3D', 'isMenor': True },
]

for c in CASES:
    file_path = os.path.join('tools', f"afiche_amber_{c['id']}.png")
    if not os.path.exists(file_path):
        print(f"File {file_path} not found yet!")
        continue

    print(f"Uploading {file_path} to Storage...")
    blob_path = f"desaparecidos/afiches/amber_{c['id']}.png"
    blob = bucket.blob(blob_path)
    blob.upload_from_filename(file_path, content_type='image/png')
    blob.make_public()
    
    # Also generate standard Firebase Storage download token URL
    storage_url = f"https://firebasestorage.googleapis.com/v0/b/{bucket.name}/o/{urllib.parse.quote(blob_path, safe='')}?alt=media"
    print(f"Uploaded: {storage_url}")

    # Build canonical URLs
    portal_url = f"https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/{c['code']}"
    nota_type = 'nota_alerta_menor' if c['isMenor'] else 'nota_alerta_mujer'
    nota_url = f"https://desaparecidosenperu.policia.gob.pe/Desaparecidos/{nota_type}/{c['code']}"

    # Update Firestore
    doc_ref = db.collection('desaparecidos').document(c['id'])
    doc_ref.update({
        'imagen_ficha_url': storage_url,
        'portal_url': portal_url,
        'nota_alerta_url': nota_url
    })
    print(f"Updated Firestore for {c['id']}")

print("All Amber afiches processed and updated in Firestore!")

