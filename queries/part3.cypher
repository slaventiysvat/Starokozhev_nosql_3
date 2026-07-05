// ============================================================
// part3.cypher — запити різної складності
// ============================================================

// == Базові запити ============================================================

// Запит 1: Всі фільми жанру "Thriller" із середнім рейтингом > 4.0
// Проходимо: Genre → Movie → RATED, групуємо по фільму, фільтруємо avg.
// Умова ratingCount >= 10 усуває фільми з одиничними оцінками.
MATCH (g:Genre {name: 'Thriller'})<-[:HAS_GENRE]-(m:Movie)<-[r:RATED]-()
WITH m, avg(r.rating) AS avgRating, count(r) AS ratingCount
WHERE avgRating > 4.0 AND ratingCount >= 10
RETURN m.title, round(avgRating * 100) / 100 AS avgRating, ratingCount
ORDER BY avgRating DESC, ratingCount DESC
LIMIT 20;

// Запит 2: Користувачі, які поставили оцінку 5 більш ніж 50 фільмам
// Фільтруємо ребра за rating = 5, рахуємо їх кількість на користувача.
MATCH (u:User)-[r:RATED]->()
WHERE r.rating = 5
WITH u, count(r) AS fiveStarCount
WHERE fiveStarCount > 50
RETURN u.userId, u.gender, u.age, fiveStarCount
ORDER BY fiveStarCount DESC;

// == Запити середнього рівня ==================================================

// Запит 3: Фільми, які обидва користувачі (userId=1 і userId=2) оцінили >= 4
// Два шляхи від різних User-вузлів сходяться на одному Movie.
MATCH (u1:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User {userId: 2})
WHERE r1.rating >= 4 AND r2.rating >= 4
RETURN m.title,
       r1.rating AS user1Rating,
       r2.rating AS user2Rating,
       (r1.rating + r2.rating) AS totalScore
ORDER BY totalScore DESC;

// Запит 4: Жанри зі стабільно високими оцінками — середній рейтинг і кількість
// Фільтр >= 1000 виключає нішеві жанри з мало оцінок.
MATCH (g:Genre)<-[:HAS_GENRE]-(m:Movie)<-[r:RATED]-()
WITH g, avg(r.rating) AS avgRating, count(r) AS totalRatings
WHERE totalRatings >= 1000
RETURN g.name,
       round(avgRating * 100) / 100 AS avgRating,
       totalRatings
ORDER BY avgRating DESC;

// == Складні запити ===========================================================

// Запит 5: Рекомендація — "користувачі зі схожими смаками також дивилися"
// Крок 1: знаходимо схожих користувачів (>= 5 спільних фільмів з рейтингом >= 4)
// Крок 2: збираємо фільми, які вони дивилися, але target ще не бачив
MATCH (target:User {userId: 1})-[r1:RATED]->(m:Movie)<-[r2:RATED]-(similar:User)
WHERE r1.rating >= 4 AND r2.rating >= 4 AND target <> similar
WITH target, similar, count(m) AS commonMovies
WHERE commonMovies >= 5
WITH target, similar, commonMovies
ORDER BY commonMovies DESC
LIMIT 20
MATCH (similar)-[r:RATED]->(rec:Movie)
WHERE r.rating >= 4
  AND NOT EXISTS { (target)-[:RATED]->(rec) }
RETURN rec.title,
       count(similar) AS recommendedBy,
       round(avg(r.rating) * 100) / 100 AS avgRating
ORDER BY recommendedBy DESC, avgRating DESC
LIMIT 15;

// Запит 6: Найкоротший ланцюжок зв'язку між двома користувачами через спільні фільми
// Шлях вигляду: User -[:RATED]-> Movie <-[:RATED]- User ...
// Довжина 2 = один спільний фільм, 4 = два проміжних користувачі тощо.
MATCH path = shortestPath(
  (u1:User {userId: 1})-[*]-(u2:User {userId: 500})
)
WHERE ALL(r IN relationships(path) WHERE type(r) = 'RATED')
RETURN length(path) AS pathLength,
       [n IN nodes(path) |
         CASE
           WHEN n:User  THEN 'User:'  + toString(n.userId)
           WHEN n:Movie THEN 'Movie:' + n.title
         END
       ] AS pathNodes;
