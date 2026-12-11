## Explain Extended New Year 2027: LinkedIn puzzle solvers in SQL

### About

This repository contains code for the blog post [Happy New Year: LinkedIn puzzle solvers in SQL](https://explainextended.com/2026/12/31/happy-new-year-linkedin-puzzle-solvers-in-sql/).

The SQL in the article was checked to run on PostgreSQL 19.0

Some of the queries used in the article require a table. Create a clean database called `explainextended2027` (preferably in Docker) and run this bash code:

```bash
curl -s https://raw.githubusercontent.com/jesstess/Scrabble/refs/heads/master/scrabble/sowpods.txt | \
psql explainextended2027 \
  -c "CREATE TABLE IF NOT EXISTS sowpods (word TEXT NOT NULL PRIMARY KEY)" \
  -c '\copy sowpods from stdin'
```

**Enjoy!**
