import io, re
from fastapi import FastAPI, UploadFile, HTTPException
from fastapi.responses import Response
from PIL import Image
import UnityPy
app = FastAPI()
Image.MAX_IMAGE_PIXELS = 25_000_000
@app.get('/')
def health(): return {'status':'online'}
@app.post('/replace')
def replace(bundle: UploadFile, image: UploadFile):
    try:
        raw = bundle.file.read(64*1024*1024+1)
        picture = image.file.read(20*1024*1024+1)
        if len(raw)>64*1024*1024 or len(picture)>20*1024*1024: raise ValueError('Archivo demasiado grande')
        if not raw.startswith(b'UnityFS\0'): raise ValueError('Se requiere UnityFS')
        img = Image.open(io.BytesIO(picture)).convert('RGBA')
        env = UnityPy.load(raw)
        count = 0
        for obj in env.objects:
            if obj.type.name != 'Texture2D': continue
            tex = obj.read()
            if not re.search(r'sky|skydome|skybox|cloud|cielo', tex.m_Name, re.I): continue
            old = tex.image
            tex.image = img.resize(old.size, Image.Resampling.LANCZOS)
            tex.save()
            count += 1
        if not count: raise ValueError('No se identificaron texturas de cielo por nombre; no se modificó el archivo')
        output = env.file.save()
        check = UnityPy.load(output)
        if not output.startswith(b'UnityFS\0') or sum(o.type.name=='Texture2D' for o in check.objects) != sum(o.type.name=='Texture2D' for o in env.objects): raise ValueError('Falló la verificación estructural')
        return Response(output, media_type='application/octet-stream', headers={'X-Replaced':str(count)})
    except Exception as exc:
        raise HTTPException(422, detail=str(exc)) from exc
