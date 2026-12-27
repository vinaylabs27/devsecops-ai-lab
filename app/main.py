"""notes-api: FastAPI entry point.

Run locally:  uvicorn app.main:app --reload
"""

from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Query
from pydantic import BaseModel, Field

from app import db


@asynccontextmanager
async def lifespan(_app: FastAPI):
    db.init_db()
    yield


app = FastAPI(title="notes-api", version="1.0.0", lifespan=lifespan)


class NoteIn(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    body: str = Field(default="", max_length=5000)


class NoteOut(BaseModel):
    id: int
    title: str
    body: str
    owner: str
    created_at: str


@app.get("/health")
def health() -> dict:
    return {"status": "ok"}


@app.post("/notes", response_model=NoteOut, status_code=201)
def create_note(note: NoteIn) -> dict:
    return db.create_note(note.title, note.body)


@app.get("/notes", response_model=list[NoteOut])
def list_notes() -> list[dict]:
    return db.list_notes()


# Declared before /notes/{note_id} so "count" is not read as a note id.
@app.get("/notes/count")
def count_notes() -> dict[str, int]:
    return {"count": db.count_notes()}


# Declared before /notes/{note_id} so "search" is not read as a note id.
@app.get("/notes/search", response_model=list[NoteOut])
def search_notes(q: str = Query(min_length=1, max_length=100)) -> list[dict]:
    return db.search_notes(q)


@app.get("/notes/{note_id}", response_model=NoteOut)
def get_note(note_id: int) -> dict:
    note = db.get_note(note_id)
    if note is None:
        raise HTTPException(status_code=404, detail="Note not found")
    return note
