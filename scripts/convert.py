"""
convert.py — запустіть один раз перед завантаженням у Neo4j.
Конвертує файли MovieLens (.dat, Latin-1, роздільник ::)
у CSV (UTF-8, роздільник ,) та кладе їх у папку import/.
"""
import csv
import os

os.makedirs("import", exist_ok=True)

# == movies.dat: MovieID::Title::Genres =======================================
with open("movies.dat", encoding="latin-1") as f_in, \
     open("import/movies.csv", "w", newline="", encoding="utf-8") as f_out:
    writer = csv.writer(f_out)
    writer.writerow(["movieId", "title", "genres"])
    for line in f_in:
        parts = line.strip().split("::")
        if len(parts) == 3:
            writer.writerow(parts)

print("movies.csv: OK")

# == ratings.dat: UserID::MovieID::Rating::Timestamp ==========================
with open("ratings.dat", encoding="latin-1") as f_in, \
     open("import/ratings.csv", "w", newline="", encoding="utf-8") as f_out:
    writer = csv.writer(f_out)
    writer.writerow(["userId", "movieId", "rating", "timestamp"])
    for line in f_in:
        parts = line.strip().split("::")
        if len(parts) == 4:
            writer.writerow(parts)

print("ratings.csv: OK")

# == users.dat: UserID::Gender::Age::Occupation::Zip ==========================
with open("users.dat", encoding="latin-1") as f_in, \
     open("import/users.csv", "w", newline="", encoding="utf-8") as f_out:
    writer = csv.writer(f_out)
    writer.writerow(["userId", "gender", "age", "occupation"])
    for line in f_in:
        parts = line.strip().split("::")
        if len(parts) >= 4:
            writer.writerow(parts[:4])  # zip не потрібен

print("users.csv: OK")
print("Всі файли готові у папці import/")
