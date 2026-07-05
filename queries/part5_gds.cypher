// ============================================================
// part5_gds.cypher — графові алгоритми через Graph Data Science
// Запускати секціями послідовно.
// ============================================================

// ============================================================
// 5.1 PageRank на графі фільмів
// ============================================================

// Крок 1: Матеріалізуємо ребра фільм-фільм через спільних користувачів.
// Два фільми пов'язані, якщо одні й ті ж користувачі оцінили обидва >= 4.
// weight = кількість спільних глядачів.
// id(m1) < id(m2) — уникаємо дублювання пари (A,B) і (B,A).
// Фільтр size > 20 — виключаємо нішеві фільми з малою аудиторією.
MATCH (m1:Movie)<-[r1:RATED]-(u:User)-[r2:RATED]->(m2:Movie)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND id(m1) < id(m2)
WITH m1, m2, count(u) AS weight
WHERE size([(m1)<-[:RATED]-() | 1]) > 20
  AND size([(m2)<-[:RATED]-() | 1]) > 20
WITH m1, m2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (m1)-[co:CO_RATED]-(m2)
SET co.weight = weight;

// Крок 2: Створюємо проєкцію графа в пам'яті GDS.
// GDS не працює безпосередньо зі збереженим графом — потрібна проєкція.
CALL gds.graph.project(
  'movieGraph',
  'Movie',
  { CO_RATED: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Запускаємо PageRank.
// dampingFactor=0.85 — стандарт (15% "випадкових переходів").
// Високий PageRank = фільм, пов'язаний з іншими популярними фільмами,
// тобто його дивляться люди з різноманітними смаками.
CALL gds.pageRank.stream('movieGraph', {
  maxIterations: 20,
  dampingFactor: 0.85,
  relationshipWeightProperty: 'weight'
})
YIELD nodeId, score
WITH gds.util.asNode(nodeId) AS movie, score
RETURN movie.title, movie.year,
       round(score * 10000) / 10000 AS pageRank
ORDER BY pageRank DESC
LIMIT 15;

// Крок 4: Видаляємо проєкцію та тимчасові ребра.
CALL gds.graph.drop('movieGraph');
MATCH ()-[co:CO_RATED]-() DELETE co;


// ============================================================
// 5.2 Виявлення спільнот (Louvain)
// ============================================================

// Крок 1: Матеріалізуємо ребра користувач-користувач.
// Два користувачі схожі, якщо обидва оцінили одні фільми >= 4.
// weight = кількість спільно оцінених фільмів.
MATCH (u1:User)-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND id(u1) < id(u2)
WITH u1, u2, count(m) AS weight
WITH u1, u2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (u1)-[sim:SIMILAR]-(u2)
SET sim.weight = weight;

// Крок 2: Проєкція графа схожості користувачів.
CALL gds.graph.project(
  'userSimilarity',
  'User',
  { SIMILAR: { orientation: 'UNDIRECTED', properties: 'weight' } }
)
YIELD graphName, nodeCount, relationshipCount;

// Крок 3: Louvain — знаходимо кластери користувачів зі схожими смаками.
// Виводимо топ-10 кластерів за розміром.
CALL gds.louvain.stream('userSimilarity')
YIELD nodeId, communityId
WITH gds.util.asNode(nodeId) AS user, communityId
RETURN communityId, count(user) AS communitySize
ORDER BY communitySize DESC
LIMIT 10;

// Крок 4: Три найпопулярніші жанри для кожного з топ-5 кластерів.
// Дозволяє інтерпретувати "характер" кожної спільноти.
CALL gds.louvain.stream('userSimilarity')
YIELD nodeId, communityId
WITH gds.util.asNode(nodeId) AS user, communityId
// Беремо лише топ-5 кластерів за розміром
WITH user, communityId
ORDER BY communityId
MATCH (user)-[r:RATED]->(m:Movie)-[:HAS_GENRE]->(g:Genre)
WHERE r.rating >= 4
WITH communityId, g.name AS genre, count(*) AS cnt
ORDER BY communityId, cnt DESC
WITH communityId, collect({genre: genre, cnt: cnt})[0..3] AS topGenres
RETURN communityId, topGenres
ORDER BY communityId
LIMIT 5;

// Крок 5: Видаляємо проєкцію та тимчасові ребра.
CALL gds.graph.drop('userSimilarity');
MATCH ()-[sim:SIMILAR]-() DELETE sim;


// ============================================================
// 5.3 Найкоротший шлях між користувачами (вбудований shortestPath)
// ============================================================
// Не використовуємо GDS — вбудований алгоритм Neo4j BFS працює
// напряму на RATED-ребрах без побудови проміжного графа в пам'яті.
// Шлях: User -[:RATED]-> Movie <-[:RATED]- User ...
// Довжина 2 = один спільний фільм, 4 = через проміжного користувача.

// Пара 1: userId=1 → userId=100
MATCH path = shortestPath(
  (u1:User {userId: 1})-[:RATED*1..10]-(u2:User {userId: 100})
)
RETURN length(path) AS pathLength,
       [n IN nodes(path) |
         CASE
           WHEN n:User  THEN 'User:'  + toString(n.userId)
           WHEN n:Movie THEN 'Movie:' + n.title
         END] AS chain;

// Пара 2: userId=1 → userId=500
MATCH path = shortestPath(
  (u1:User {userId: 1})-[:RATED*1..10]-(u2:User {userId: 500})
)
RETURN length(path) AS pathLength,
       [n IN nodes(path) |
         CASE
           WHEN n:User  THEN 'User:'  + toString(n.userId)
           WHEN n:Movie THEN 'Movie:' + n.title
         END] AS chain;

// Пара 3: userId=42 → userId=3000 (далекі користувачі)
MATCH path = shortestPath(
  (u1:User {userId: 42})-[:RATED*1..10]-(u2:User {userId: 3000})
)
RETURN length(path) AS pathLength,
       [n IN nodes(path) |
         CASE
           WHEN n:User  THEN 'User:'  + toString(n.userId)
           WHEN n:Movie THEN 'Movie:' + n.title
         END] AS chain;
