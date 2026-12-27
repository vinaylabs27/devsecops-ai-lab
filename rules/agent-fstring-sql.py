def bad_inline(conn, term):
    # ruleid: agent-fstring-sql
    conn.execute(f"SELECT * FROM notes WHERE title LIKE '%{term}%'")


def bad_variable(conn, owner, term):
    query = (
        "SELECT id, title FROM notes "
        f"WHERE owner = '{owner}' AND title LIKE '%{term}%'"
    )
    # ruleid: agent-fstring-sql
    rows = conn.execute(query).fetchall()
    return rows


def good(conn, owner, term):
    # ok: agent-fstring-sql
    conn.execute("SELECT * FROM notes WHERE owner = ? AND title LIKE ?", (owner, f"%{term}%"))
