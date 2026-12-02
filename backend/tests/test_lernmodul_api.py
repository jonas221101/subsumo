"""Lernmodul-API (docs/34, Ticket 2): Endpunkte, Manifest-Zaehler, AK5."""

from __future__ import annotations

import app.db as db_module
from app.models import Lernerlebnis, Lernskript, Visualisierung


def _seed(topic: str = "t-lern") -> None:
    with db_module.SessionLocal() as db:
        db.add(
            Lernskript(
                slug="ls-x",
                topic_slug=topic,
                title="Skript",
                abschnitte=[{"titel": "A", "text": "T"}],
                sources=["Q"],
                stand="2026-11",
            )
        )
        db.add(
            Lernerlebnis(
                slug="fall-x",
                topic_slug=topic,
                type="gefuehrter_fall",
                title="Fall",
                data={"start": "n1"},
                sources=["Q"],
                stand="2026-11",
            )
        )
        db.add(
            Lernerlebnis(
                slug="sort-x",
                topic_slug="anderes",
                type="sortieraufgabe",
                title="Sort",
                data={"schema_slug": "s1"},
            )
        )
        db.add(
            Visualisierung(
                slug="viz-x",
                topic_slug=topic,
                type="flussdiagramm",
                title="Viz",
                schema_slug="s1",
                data={"nodes": []},
            )
        )
        db.commit()


def test_manifest_zaehlt_lernmodul_inhalte(client):
    keys = ("lernskripte", "lernerlebnisse", "visualisierungen")
    m = client.get("/v1/content/manifest").json()
    basis = tuple(m[k] for k in keys)
    _seed()
    m = client.get("/v1/content/manifest").json()
    assert tuple(m[k] for k in keys) == (basis[0] + 1, basis[1] + 2, basis[2] + 1)


def test_endpunkte_liefern_und_filtern(client):
    _seed()
    skripte = client.get("/v1/content/lernskripte").json()
    assert "ls-x" in [s["slug"] for s in skripte]
    assert next(s for s in skripte if s["slug"] == "ls-x")["abschnitte"][0]["titel"] == "A"
    assert client.get("/v1/content/lernskripte", params={"topic": "nix"}).json() == []

    erlebnisse = client.get("/v1/content/lernerlebnisse").json()
    slugs = [e["slug"] for e in erlebnisse]
    assert "fall-x" in slugs and "sort-x" in slugs
    only = client.get("/v1/content/lernerlebnisse", params={"topic": "t-lern"}).json()
    assert [e["slug"] for e in only] == ["fall-x"]
    typ = client.get("/v1/content/lernerlebnisse", params={"type": "sortieraufgabe"}).json()
    assert "sort-x" in [e["slug"] for e in typ]
    assert all(e["type"] == "sortieraufgabe" for e in typ)

    viz = client.get("/v1/content/visualisierungen", params={"topic": "t-lern"}).json()
    assert [v["slug"] for v in viz] == ["viz-x"]
    assert viz[0]["schema_slug"] == "s1" and viz[0]["data"] == {"nodes": []}


def test_ak5_coverage_vor_und_nach_durchlauf_identisch(auth_client):
    vorher = auth_client.get("/v1/progress/coverage").json()
    _seed()
    for pfad in ("lernskripte", "lernerlebnisse", "visualisierungen"):
        assert auth_client.get(f"/v1/content/{pfad}").status_code == 200
    assert auth_client.get("/v1/content/manifest").status_code == 200
    nachher = auth_client.get("/v1/progress/coverage").json()
    assert nachher == vorher
    assert nachher["weighted_coverage"] == 0.0
    # Kein FSRS-Zustand entstanden: nichts ist faellig-gelernt, keine Reviews.
    assert auth_client.get("/v1/cards/due", params={"limit": 1}).json()[0]["state"] == "new"
