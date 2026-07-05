// ============================================================
// part2_load.cypher — завантаження даних MovieLens у Neo4j
// Запускати секціями послідовно у Neo4j Browser або cypher-shell
// ============================================================

// == Індекси (створюємо ДО завантаження ребер) ================================
// Індекси прискорюють MERGE при створенні ребер: без них Neo4j
// робить full-scan на кожен рядок CSV.

CREATE INDEX user_id IF NOT EXISTS FOR (u:User)  ON (u.userId);
CREATE INDEX movie_id IF NOT EXISTS FOR (m:Movie) ON (m.movieId);
CREATE INDEX genre_name IF NOT EXISTS FOR (g:Genre) ON (g.name);

// == 1. Завантаження користувачів =============================================
// MERGE гарантує ідемпотентність — повторний запуск не дублює вузли.
LOAD CSV WITH HEADERS FROM 'file:///users.csv' AS row
MERGE (u:User {userId: toInteger(row.userId)})
SET u.gender     = row.gender,
    u.age        = toInteger(row.age),
    u.occupation = toInteger(row.occupation);

// == 2. Завантаження фільмів та жанрів ========================================
// Одночасно створюємо Movie, витягуємо рік із заголовку "(1995)"
// і прив'язуємо кожен жанр через ребро HAS_GENRE.
LOAD CSV WITH HEADERS FROM 'file:///movies.csv' AS row
MERGE (m:Movie {movieId: toInteger(row.movieId)})
SET m.title = row.title,
    m.year  = toInteger(substring(row.title, size(row.title) - 5, 4))
WITH m, row
UNWIND split(row.genres, '|') AS genreName
MERGE (g:Genre {name: genreName})
MERGE (m)-[:HAS_GENRE]->(g);

// == 3. Завантаження оцінок через apoc.periodic.iterate =======================
// Оцінок ~1M — не можна завантажити однією транзакцією (таймаут/пам'ять).
// apoc.periodic.iterate розбиває роботу на батчі по batchSize рядків.
// parallel: false — безпечний режим, щоб не конфліктувати на MERGE вузлів.
CALL apoc.periodic.iterate(
  'LOAD CSV WITH HEADERS FROM "file:///ratings.csv" AS row RETURN row',
  'MATCH (u:User  {userId:  toInteger(row.userId)})
   MATCH (m:Movie {movieId: toInteger(row.movieId)})
   MERGE (u)-[r:RATED]->(m)
   SET r.rating    = toFloat(row.rating),
       r.timestamp = toInteger(row.timestamp)',
  {batchSize: 5000, parallel: false}
);

// == Перевірка результату =====================================================
MATCH (u:User)   RETURN count(u) AS users;
MATCH (m:Movie)  RETURN count(m) AS movies;
MATCH (g:Genre)  RETURN count(g) AS genres;
MATCH ()-[r:RATED]->()    RETURN count(r) AS ratings;
MATCH ()-[r:HAS_GENRE]->() RETURN count(r) AS genreLinks;
