# ArtMuseum
# Источник: https://github.com/MuseumofModernArt/collection (CC0)

import pandas as pd


def year(value):
    if len(value) == 4 and value.isdigit() and 1000 <= int(value) <= 2100:
        return int(value)
    return None


def size(value):
    try:
        value = round(float(value), 2)
        if 0 < value < 1000000:
            return value
    except ValueError:
        pass
    return None


def text(value):
    if value == '' or value is None:
        return 'NULL'
    return "'" + value.replace("'", "''") + "'"


def day(days):
    return f'(CURRENT_DATE - ({days}))'


def timestamp(days, minutes):
    return f"({day(days)}::timestamp + INTERVAL '{minutes} minutes')"


def insert(table, columns, data):
    if len(data) > 0:
        f.write(f'INSERT INTO {table} ({columns}) VALUES\n')
        values = []
        for row in data:
            items = []
            for value in row:
                if value is None:
                    items.append('NULL')
                else:
                    items.append(str(value))
            values.append('(' + ', '.join(items) + ')')
        f.write(',\n'.join(values) + ';\n\n')
    print(table, len(data))
    counts.append(len(data))


# Реальные сведения из MoMA.
artists_df = pd.read_csv('moma_data/Artists.csv', dtype=str, keep_default_na=False)
arts_df = pd.read_csv('moma_data/Artworks.csv', dtype=str, keep_default_na=False)

source_artists = {}
if 'ArtistBio' not in artists_df.columns:
    artists_df['ArtistBio'] = ''
for row in artists_df[['ConstituentID', 'DisplayName', 'BeginDate', 'EndDate', 'ArtistBio']].itertuples(index=False, name=None):
    source_id, name, born, died, bio = row
    if source_id.isdigit() and name and len(name) <= 200:
        born = year(born)
        died = year(died)
        if born is not None and died is not None and died < born:
            died = None
        source_artists[source_id] = (text(name), born, died, text(bio))

columns = ['ObjectID', 'Title', 'ConstituentID', 'Date', 'Classification',
           'Medium', 'DateAcquired', 'Height (cm)', 'Width (cm)', 'Depth (cm)']
works = []
other_works = []
seen = []
techniques = {'painting': 300, 'sculpture': 150, 'installation': 50}
selected_count = {'painting': 0, 'sculpture': 0, 'installation': 0}
for row in arts_df[columns].itertuples(index=False, name=None):
    object_id, title, ids, created, technique, medium, acquired, height, width, depth = row
    technique = technique.lower().strip()
    if 'installation' in technique or (technique in ['media', 'mixed media', 'other'] and 'installation' in medium.lower()):
        technique = 'installation'
    if technique not in techniques or not title or len(title) > 200 or object_id in seen:
        continue
    if len(acquired) != 10 or acquired[4] != '-' or acquired[7] != '-' or acquired >= '2021-01-01':
        continue
    created = year(created)
    if created is not None and created > int(acquired[:4]):
        continue
    author_ids = []
    valid = True
    for author in ids.split(','):
        author = author.strip()
        if author not in source_artists:
            valid = False
        if author not in author_ids:
            author_ids.append(author)
    if not valid:
        continue
    work = (object_id, title, author_ids, created, technique, acquired,
            size(height), size(width), size(depth))
    seen.append(object_id)
    if selected_count[technique] < techniques[technique]:
        works.append(work)
        selected_count[technique] += 1
    else:
        other_works.append(work)

# Если одной техники недостаточно, добираем другие реальные работы.
works += other_works[:500 - len(works)]
if len(works) != 500:
    raise ValueError('Недостаточно подходящих записей в CSV MoMA.')

artists = []
artist_ids = {}
arts_artists = []
for i in range(len(works)):
    for source_id in works[i][2]:
        if source_id not in artist_ids:
            artists.append(source_artists[source_id])
            artist_ids[source_id] = len(artists)
        arts_artists.append((i + 1, artist_ids[source_id], None))

# Не атрибуция MoMA.
styles = ['Импрессионизм', 'Абстракционизм', 'Реализм']
halls = []
for i in range(3):
    number = 101 + i
    halls.append((number, text(f'Зал {number}'), 1, i * 20, 0))

arts = []
arts_styles = []
artists_styles = []
restorations = []
for i in range(len(works)):
    object_id, title, ids, created, technique, acquired, height, width, depth = works[i]
    art_id = i + 1
    # Условное распределение по стилям
    style_id = i % len(styles) + 1
    hall_id = style_id
    if art_id > 20 and art_id % 25 == 0:
        hall_id = None
    condition = 4 + i % 7
    months = 1 if i % 4 == 0 else 12 + i % 18
    if art_id in [1, 2, 3, 4, 5]:
        condition = 8
        months = 12
    if art_id == 2:
        months = 27  # срок реставрации истек
    if art_id == 3:
        condition = 3  # нельзя транспортировать
    if art_id == 5:
        months = 20  # реставрация в ближайшие 6 месяцев
    last = f"(CURRENT_DATE - INTERVAL '{months} months')::date"
    if art_id > 20 and art_id % 23 == 0:
        last = None  # еще не реставрировалась
    transport = 'TRUE' if condition >= 5 else 'FALSE'
    arts.append((text(title), created, text(technique), height, width, depth,
                 condition, i % 10 + 1, transport, 4 + i % 5, text(acquired), last, 24, hall_id))
    arts_styles.append((art_id, style_id))
    for source_id in ids:
        pair = (artist_ids[source_id], style_id)
        if pair not in artists_styles:
            artists_styles.append(pair)
    if last is not None:
        restorations.append((art_id, last, last, text('completed')))

# Выставки
exhibitions = []
exhibition_arts = []
reserved = []
for source_id in artist_ids:
    if artist_ids[source_id] % 5 == 0:
        reserved.append(source_id)
regular = []
safe = []
for i in range(6, len(works)):
    art_id = i + 1
    allowed = True
    for author in works[i][2]:
        if author in reserved:
            allowed = False
    if arts[i][13] is not None and allowed and arts[i][11] is not None:
        # Исторические выставки закончились до последней реставрации этих работ.
        if i % 4 == 0:
            regular.append(art_id)
        if arts[i][8] == 'TRUE' and (i % 4 == 0 or 12 + i % 18 <= 17):
            safe.append(art_id)
if len(regular) < 20 or len(safe) < 24:
    raise ValueError('Недостаточно работ для выставок. Проверьте исходные CSV.')
for i in range(10):
    start = 1260 - i * 105
    exhibitions.append((text(f'Диалог с искусством {i + 1}'), text(', '.join(styles)), day(start), day(start - 29), i % 10 + 1))
    for j in range(20):
        art_id = regular[(i * 20 + j) % len(regular)]
        exhibition_arts.append((i + 1, art_id))
exhibitions.append((text('Искусство настоящего'), text(', '.join(styles)), day(1), day(-29), 1))
exhibitions.append((text('Новые перспективы'), text(', '.join(styles)), day(-35), day(-64), 2))
exhibition_arts.append((11, 1))
for art_id in safe[:12]:
    exhibition_arts.append((11, art_id))
for art_id in safe[12:24]:
    exhibition_arts.append((12, art_id))

# Синтетические посетители, билеты, аудиогиды и посещения выставок.
first_names = ['Анна', 'Мария', 'Елена', 'Ольга', 'Ирина', 'Софья',
               'Александр', 'Дмитрий', 'Павел', 'Михаил']
last_names = ['Смирнов', 'Иванов', 'Петров', 'Соколов', 'Волков', 'Морозов',
              'Кузнецов', 'Орлов', 'Лебедев', 'Попов']
visitors = []
for i in range(500):
    first = i % 10
    surname = last_names[i // 10 % 10]
    if first < 6:
        surname += 'а'
    visitors.append((text(first_names[first] + ' ' + surname), text(f'visitor{i + 1}@example.org'), None))
curators = []
for i in range(10):
    curators.append((visitors[i * 11][0],))

tickets = []
issues = []
visits = []
reviews = []
views = []
visible = []
for i in range(len(arts)):
    if arts[i][13] is not None:
        visible.append(i + 1)
for e in range(11):
    start = 1260 - e * 105 if e < 10 else 1
    days = 10 if e < 10 else 1
    for d in range(days):
        date = start - d
        for j in range(6 + d % 7):
            ticket_id = len(tickets) + 1
            minute = 600 + j * 20
            ticket_type = ['adult', 'child', 'discount'][ticket_id % 3]
            price = [800, 300, 400][ticket_id % 3]
            tickets.append((ticket_id % 500 + 1, text(ticket_type), price, day(date),
                            timestamp(date, minute) + '::time', timestamp(date, minute + 120) + '::time',
                            timestamp(date, minute - 60)))
            visits.append((e + 1, ticket_id, timestamp(date, minute + 5), timestamp(date, minute + 35 + (ticket_id % 4) * 10)))
            if ticket_id % 2 == 0:
                reviews.append((len(visits), 1 + (ticket_id // 2) % 5, text('Отзыв о выставке')))
                issues.append((j + 1, ticket_id, timestamp(date, minute + 2), timestamp(date, minute + 115)))
            # Первые 20 работ получают больше просмотров; остальные — меньше.
            for k in range(4):
                art_id = (ticket_id + k * 5) % 20 + 1
                views.append((art_id, ticket_id, timestamp(date, minute + 15 + k * 15)))
            art_id = visible[ticket_id % len(visible)]
            if art_id > 20:
                views.append((art_id, ticket_id, timestamp(date, minute + 80)))
for i in range(20):
    tickets.append((i + 1, text('adult'), 800, day(-i - 1), None, None, timestamp(0, 480)))

guides = []
guide_arts = []
for i in range(1, 21):
    guides.append((text(f'AG-{i:03d}'), text('available')))
    for j in range(20):
        title = works[j][1]
        guide_arts.append((i, j + 1, 1, text('Произведение: ' + title)))
        guide_arts.append((i, j + 1, 2, text('Artwork: ' + title)))

# Переходы между залами и история перемещений.
connections = []
for i in range(1, len(halls)):
    connections.append((i, i + 1, 2))
    connections.append((i + 1, i, 2))
movements = []
for i in range(len(arts)):
    hall = arts[i][13]
    if hall is not None and i % 4 == 0:
        previous = hall - 1 if hall > 1 else hall + 1
        movements.append((i + 1, previous, hall, timestamp(1400, 480)))

counts = []
with open('sql/generated_data.sql', 'w', encoding='utf-8') as f:
    f.write('-- ArtMuseum\n')
    f.write('-- MoMA Collection (CC0): https://github.com/MuseumofModernArt/collection\n')
    f.write('-- Стили назначены условно, а внутренние процессы смоделированы\n')
    f.write('-- Неоднозначные годы создания и неизвестные размеры: NULL\n')
    f.write('SET search_path TO art_museum, public;\n\n')
    insert('styles', 'name', [(text(s),) for s in styles])
    insert('artists', 'full_name, birth_year, death_year, biography', artists)
    insert('halls', 'hall_number, name, floor, map_x, map_y', halls)
    insert('curators', 'full_name', curators)
    insert('languages', 'name', [(text(s),) for s in ['Русский', 'Английский']])
    insert('arts', 'title, creation_year, technique, height_cm, width_cm, depth_cm, condition_score, value_score, transport_allowed, viewing_time_minutes, acquisition_date, last_restoration_date, restoration_interval_months, hall_id', arts)
    insert('arts_artists', 'art_id, artist_id, contribution', arts_artists)
    insert('arts_styles', 'art_id, style_id', arts_styles)
    insert('artists_styles', 'artist_id, style_id', artists_styles)
    insert('exhibitions', 'name, theme, start_date, end_date, curator_id', exhibitions)
    insert('exhibition_arts', 'exhibition_id, art_id', exhibition_arts)
    insert('visitors', 'full_name, email, phone', visitors)
    insert('tickets', 'visitor_id, ticket_type, price, visit_date, entry_time, exit_time, purchase_datetime', tickets)
    insert('audio_guides', 'inventory_number, status', guides)
    insert('guide_issues', 'guide_id, ticket_id, issued_at, returned_at', issues)
    insert('guide_arts', 'guide_id, art_id, language_id, description', guide_arts)
    insert('exhibition_visits', 'exhibition_id, ticket_id, entry_time, exit_time', visits)
    insert('exhibition_reviews', 'visit_id, rating, comment', reviews)
    insert('art_movements', 'art_id, from_hall_id, to_hall_id, movement_date', movements)
    insert('hall_connections', 'from_hall_id, to_hall_id, travel_time_minutes', connections)
    insert('art_views', 'art_id, ticket_id, viewed_at', views)
    insert('restorations', 'art_id, planned_date, completed_date, status', restorations)

# Соответствие исходным ID MoMA для проверки происхождения записей.
with open('moma_data/moma_mapping.txt', 'w', encoding='utf-8') as f:
    f.write('art_id — MoMA ObjectID\n')
    for i in range(len(works)):
        f.write(f'{i + 1} — {works[i][0]}\n')
    f.write('\nartist_id — MoMA ConstituentID\n')
    for source_id in artist_ids:
        f.write(f'{artist_ids[source_id]} — {source_id}\n')

print('Всего записей:', sum(counts))
print('Готово: sql/generated_data.sql')
