"""Auslieferung der Lerninhalte an die Clients."""

from __future__ import annotations

import hashlib
import json

from fastapi import APIRouter, Query

from app.api.deps import DbSession
from app.models import Card, Case, Lernerlebnis, Lernskript, Schema, Topic, Visualisierung
from app.schemas import (
    CardOut,
    CaseSummaryOut,
    LernerlebnisOut,
    LernskriptOut,
    SchemaOut,
    TopicOut,
    VisualisierungOut,
)

router = APIRouter(prefix="/content", tags=["content"])


def _content_version(cards: list[Card]) -> str:
    """Return a stable version for the complete card snapshot.

    Python's ``hash()`` is intentionally randomized between processes.  The
    client instead receives the SHA-256 of a canonical representation of all
    fields exposed by the card snapshot.
    """
    snapshot = [
        {
            "slug": card.slug,
            "topic_slug": card.topic_slug,
            "type": card.type,
            "front": card.front,
            "back": card.back,
            "norms": card.norms or [],
            "sources": card.sources or [],
            "stand": card.stand,
            "content_hash": card.content_hash,
        }
        for card in sorted(cards, key=lambda card: card.slug)
    ]
    canonical = json.dumps(snapshot, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


@router.get("/manifest")
def manifest(db: DbSession) -> dict:
    """Kennzahlen und stabile Version fuer den Karten-Snapshot-Sync."""
    cards = db.query(Card).all()
    return {
        "topics": db.query(Topic).count(),
        "cards": len(cards),
        "schemata": db.query(Schema).count(),
        "cases": db.query(Case).count(),
        "lernskripte": db.query(Lernskript).count(),
        "lernerlebnisse": db.query(Lernerlebnis).count(),
        "visualisierungen": db.query(Visualisierung).count(),
        "content_version": _content_version(cards),
    }


@router.get("/topics", response_model=list[TopicOut])
def topics(db: DbSession, area: str | None = None) -> list[Topic]:
    query = db.query(Topic)
    if area:
        query = query.filter(Topic.area == area)
    return query.order_by(Topic.area, Topic.position, Topic.slug).all()


@router.get("/cards", response_model=list[CardOut])
def cards(
    db: DbSession,
    topic: str | None = None,
    type: str | None = None,
    limit: int = Query(default=500, le=2000),
) -> list[Card]:
    query = db.query(Card)
    if topic:
        query = query.filter(Card.topic_slug == topic)
    if type:
        query = query.filter(Card.type == type)
    return query.order_by(Card.slug).limit(limit).all()


@router.get("/schemata", response_model=list[SchemaOut])
def schemata(db: DbSession, area: str | None = None, topic: str | None = None) -> list[Schema]:
    query = db.query(Schema)
    if area:
        query = query.filter(Schema.area == area)
    if topic:
        query = query.filter(Schema.topic_slug == topic)
    return query.order_by(Schema.slug).all()


@router.get("/cases", response_model=list[CaseSummaryOut])
def cases(
    db: DbSession,
    area: str | None = None,
    max_difficulty: int | None = Query(default=None, ge=1, le=5),
) -> list[Case]:
    query = db.query(Case)
    if area:
        query = query.filter(Case.area == area)
    if max_difficulty:
        query = query.filter(Case.difficulty <= max_difficulty)
    return query.order_by(Case.difficulty, Case.slug).all()


@router.get("/lernskripte", response_model=list[LernskriptOut])
def lernskripte(db: DbSession, topic: str | None = None) -> list[Lernskript]:
    query = db.query(Lernskript)
    if topic:
        query = query.filter(Lernskript.topic_slug == topic)
    return query.order_by(Lernskript.slug).all()


@router.get("/lernerlebnisse", response_model=list[LernerlebnisOut])
def lernerlebnisse(
    db: DbSession, topic: str | None = None, type: str | None = None
) -> list[Lernerlebnis]:
    query = db.query(Lernerlebnis)
    if topic:
        query = query.filter(Lernerlebnis.topic_slug == topic)
    if type:
        query = query.filter(Lernerlebnis.type == type)
    return query.order_by(Lernerlebnis.slug).all()


@router.get("/visualisierungen", response_model=list[VisualisierungOut])
def visualisierungen(
    db: DbSession, topic: str | None = None, type: str | None = None
) -> list[Visualisierung]:
    query = db.query(Visualisierung)
    if topic:
        query = query.filter(Visualisierung.topic_slug == topic)
    if type:
        query = query.filter(Visualisierung.type == type)
    return query.order_by(Visualisierung.slug).all()
