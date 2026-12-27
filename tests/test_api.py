from app import db


def test_health(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_create_and_get_note(client):
    created = client.post("/notes", json={"title": "Rotate keys", "body": "Every 90 days"})
    assert created.status_code == 201
    note = created.json()
    assert note["title"] == "Rotate keys"
    assert note["owner"] == "demo"

    fetched = client.get(f"/notes/{note['id']}")
    assert fetched.status_code == 200
    assert fetched.json() == note


def test_list_notes(client):
    client.post("/notes", json={"title": "First"})
    client.post("/notes", json={"title": "Second"})
    titles = [n["title"] for n in client.get("/notes").json()]
    assert titles == ["First", "Second"]


def test_count_notes_counts_only_the_demo_owner(client):
    assert client.get("/notes/count").json() == {"count": 0}
    client.post("/notes", json={"title": "First"})
    client.post("/notes", json={"title": "Second"})
    db.create_note("Not mine", "", owner="someone-else")

    response = client.get("/notes/count")
    assert response.status_code == 200
    assert response.json() == {"count": 2}


def test_missing_note_returns_404(client):
    assert client.get("/notes/9999").status_code == 404


def test_search_finds_matching_titles(client):
    client.post("/notes", json={"title": "Pin actions by SHA"})
    client.post("/notes", json={"title": "Review agent pull requests"})
    results = client.get("/notes/search", params={"q": "SHA"}).json()
    assert [n["title"] for n in results] == ["Pin actions by SHA"]


def test_search_treats_sql_in_the_term_as_text(client):
    client.post("/notes", json={"title": "Mine"})
    db.create_note("Not mine", "", owner="someone-else")
    response = client.get("/notes/search", params={"q": "' OR '1'='1' --"})
    assert response.status_code == 200
    assert response.json() == []


def test_search_requires_a_term(client):
    assert client.get("/notes/search", params={"q": ""}).status_code == 422


def test_title_is_required(client):
    assert client.post("/notes", json={"title": ""}).status_code == 422
