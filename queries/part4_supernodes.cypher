// ============================================================
// part4_supernodes.cypher — виявлення супервузлів
// ============================================================

// == Крок 1: Знайти вузли з аномально великою кількістю ребер ================
// Рахуємо ступінь (degree) кожного вузла незалежно від типу ребра.
// Супервузол — вузол, degree якого на порядок вищий за медіану.
MATCH (n)
WITH n,
     labels(n)[0]                          AS nodeType,
     size([(n)-[]-() | 1])                 AS degree
ORDER BY degree DESC
LIMIT 30
RETURN nodeType,
       CASE
         WHEN n:User  THEN toString(n.userId)
         WHEN n:Movie THEN n.title
         WHEN n:Genre THEN n.name
       END AS nodeId,
       degree;

// == Крок 2: Окремо — ступінь вузлів Genre (очікувані супервузли) =============
// Жанрові вузли — класичні супервузли: кожен фільм пов'язаний з 1-6 жанрами,
// а "Drama" або "Comedy" можуть мати тисячі вхідних ребер.
MATCH (g:Genre)
RETURN g.name,
       size([(g)<-[:HAS_GENRE]-() | 1]) AS movieCount
ORDER BY movieCount DESC;

// == Крок 3: Ступінь Movie-вузлів (скільки оцінок отримав кожен фільм) ========
// Популярні фільми — теж супервузли за ребром RATED.
MATCH (m:Movie)
WITH m, size([(m)<-[:RATED]-() | 1]) AS ratingCount
ORDER BY ratingCount DESC
LIMIT 15
RETURN m.title, m.year, ratingCount;

// == Крок 4: Ступінь User-вузлів (найактивніші рецензенти) ====================
MATCH (u:User)
WITH u, size([(u)-[:RATED]->() | 1]) AS ratedCount
ORDER BY ratedCount DESC
LIMIT 15
RETURN u.userId, u.gender, u.age, ratedCount;
