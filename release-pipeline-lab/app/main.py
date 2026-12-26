import os

from fastapi import FastAPI

VERSION = os.getenv("APP_VERSION", "dev")
app = FastAPI(title="Release Pipeline Demo", version=VERSION)


@app.get("/")
def root():
    return {"service": "release-pipeline-demo", "version": VERSION}


@app.get("/healthz")
def health():
    return {"status": "ok"}


@app.get("/readyz")
def ready():
    return {"ready": True}
