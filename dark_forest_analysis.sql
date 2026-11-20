/* Проект «Секреты Тёмнолесья»
 * Цель проекта: изучить влияние характеристик игроков и их игровых персонажей 
 * на покупку внутриигровой валюты «райские лепестки», а также оценить 
 * активность игроков при совершении внутриигровых покупок
 * 
 * Автор: Зимин Никита Андреевич. 
 * Дата: 19.03.2026 
*/

-- Часть 1. Исследовательский анализ данных
-- Задача 1. Исследование доли платящих игроков
SELECT COUNT(id) AS user_count,
	(SELECT COUNT(id) FROM fantasy.users
 WHERE payer = 1) AS user_payer
FROM fantasy.users;
-- Общее количество игроков составляет 22 214. 
-- Общее количество платящих игроков составляет 3929.


-- 1.1. Доля платящих пользователей по всем данным:
-- Напишите ваш запрос здесь
SELECT COUNT(id) AS user_count,
	(SELECT COUNT(id) FROM fantasy.users WHERE payer = 1) AS user_payer,
	(SELECT COUNT(id) FROM fantasy.users WHERE payer = 1)::float / COUNT(id) AS payer_share
FROM fantasy.users;
--Количество платящих пользователей составляет 3929. 
--Общее число игроков составляет 22214
--Доля платящих игроков от общей составляет примерно 18 процентов. 

-- 1.2. Доля платящих пользователей в разрезе расы персонажа:
-- Напишите ваш запрос здесь

WITH all_user_race AS (
	SELECT race_id,
		COUNT(id) AS total_users
	FROM fantasy.users 
	GROUP BY race_id
),
all_pay_user AS (
	SELECT race_id,
	COUNT(id) AS user_payer
	FROM fantasy.users 
	WHERE payer = 1
	GROUP BY race_id
)
SELECT fantasy.race.race,
	all_user_race.race_id,
	all_user_race.total_users,
	all_pay_user.user_payer,
	all_pay_user.user_payer::float / all_user_race.total_users AS share_race_payer
FROM all_user_race
LEFT JOIN all_pay_user ON all_user_race.race_id = all_pay_user.race_id
INNER JOIN fantasy.race ON all_user_race.race_id = fantasy.race.race_id;
-- Из результата видно, что доля покупающих у расы Демон самая высокая.
-- Заметно,что в расе Демон наименьшее количество пользователей,и при этом самая высокая доля покупающих донатную валюту пользователей.
-- Возможно,именно эта раса самая требовательная к вливанием денеждных средств,что скорее всего известно большинству игроков.
-- У остальных рас наблюдается одинаковая динамика покупающих пользователей.

-- Задача 2. Исследование внутриигровых покупок
-- 2.1. Статистические показатели по полю amount:
-- Напишите ваш запрос здесь
SELECT COUNT(transaction_id) AS count_transaction,      
	SUM(amount) AS sum_amount, 
	MIN(amount) AS min_amount,
	MAX(amount) AS max_amount,
	AVG(amount) AS avg_amount,
	percentile_cont(0.5) WITHIN GROUP (ORDER BY amount) AS mediana_amount,
	STDDEV(amount) AS stddev_amount
FROM fantasy.events;

--Общее количество транзацкий 1.307.678(не исключая тех,кто amount = 0). Суммарная стоимость всех продаж составляет 686.615.040.
--Минимальная оплата транзакции составляла 0(не исключая нулевые amount).
--Максимальная оплата 486.615, средняя составляет примерно 526 игровой валюты. 
--Медианное значение составляет 74,8. А стандратное отклонение 2518. 
--Из разницы стадартного отколенения,а также медианного можно сказать что транзакций с маленькой суммой трат-подавляющие большинство.



-- 2.2: Аномальные нулевые покупки:
-- Напишите ваш запрос здесь
SELECT i.game_items, e.item_code ,COUNT(e.transaction_id) AS count_transaction,
	COUNT(e.transaction_id)::float / (SELECT COUNT(e.transaction_id) FROM fantasy.events AS e) AS share_null
FROM fantasy.events AS e
INNER JOIN fantasy.items AS i ON e.item_code = i.item_code
WHERE amount = 0
GROUP BY e.item_code,i.game_items;

--количество транзакций что составляют по цене 0 малое число по сравнению с общим а именно-907.Их следует исключить из подсчёта. 
--код предмета в котором сосредоточены все нулевые транзакции - 6010. А его название в игре Book of Legends. 
--Доля транзакций с нулевым amount составляет 0,0006... доли. Что крайне низко,это даёт нам понять что исключение таких транзакций из подсчёта не повлияет на данные.


-- 2.3: Популярные эпические предметы:
-- Напишите ваш запрос здесь
SELECT i.game_items,
	e.item_code,
	COUNT(e.transaction_id) AS group_transaction,
	COUNT(e.transaction_id)::float / SUM(COUNT(transaction_id)) OVER() AS share_transaction
FROM fantasy.events AS e
INNER JOIN fantasy.items AS i ON e.item_code = i.item_code
WHERE amount > 0  
GROUP BY i.game_items, e.item_code 
ORDER BY group_transaction DESC;
--item 6010(Book of Legends),является наибольшим и по количеству транзакций и соотвественно по доле всех транзакций.
--его доля составляет 0.768... от общего числа транзакций. Но для более точных выводов касательно доходов от транзакций необходим более точный анализ.


SELECT item_code,
	COUNT(DISTINCT id) AS item_code_user,
	COUNT(DISTINCT id)::float / (SELECT COUNT(DISTINCT id) FROM fantasy.events WHERE amount > 0)
FROM fantasy.events
WHERE amount > 0 
GROUP BY item_code
ORDER BY item_code_user DESC;
--
-- Часть 2. Решение ad hoc-задачи
-- Задача: Зависимость активности игроков от расы персонажа:
-- Напишите ваш запрос здесь
WITH users_by_race AS (
    SELECT 
        race_id,
        COUNT(id) AS total_user_race
    FROM fantasy.users 
    GROUP BY race_id
),
buyers_stat AS (
    SELECT 
        buyers.race_id,
        COUNT(*) AS total_buyers,
        AVG(buyers.payer) AS payer_buyers_share
    FROM (
        SELECT DISTINCT -- один пользователь = одна строка 
            u.id,
            u.race_id,
            u.payer
        FROM fantasy.events AS e
        INNER JOIN fantasy.users AS u ON e.id = u.id
        WHERE e.amount > 0
    ) AS buyers
    GROUP BY buyers.race_id
),
orders_stat AS (
    SELECT
        u.race_id,
        e.id,
        COUNT(*) AS orders_per_user,
        SUM(e.amount) AS total_amount_per_user,
        AVG(e.amount) AS avg_amount_per_order
    FROM fantasy.events AS e
    INNER JOIN fantasy.users AS u ON e.id = u.id
    WHERE e.amount > 0
    GROUP BY u.race_id, e.id
)
SELECT
    r.race,
    ubr.race_id,
    ubr.total_user_race,
    bs.total_buyers,
    bs.total_buyers::float / ubr.total_user_race AS buyers_share,
    bs.payer_buyers_share,
    AVG(os.orders_per_user)::float AS avg_orders_per_user,
    AVG(os.avg_amount_per_order)::float AS avg_amount_per_order,
    AVG(os.total_amount_per_user)::float AS avg_total_amount_per_user
FROM users_by_race AS ubr
LEFT JOIN buyers_stat AS bs ON ubr.race_id = bs.race_id
LEFT JOIN orders_stat AS os ON ubr.race_id = os.race_id
INNER JOIN fantasy.race AS r ON ubr.race_id = r.race_id
GROUP BY
    r.race,
    ubr.race_id,
    ubr.total_user_race,
    bs.total_buyers,
    bs.payer_buyers_share
ORDER BY ubr.total_user_race DESC;

 
-- ФИНАЛЬНЫЕ ВЫВОДЫ. 
-- 1.Доля платящих игроков по сравнению со всеми пользователями составляет 0,1768.. или иначе говоря примерно 18 процентов.
-- Доля платящих игроков самая высокая у расы "Demon"-несмотря на то что в ней наименьшее количество игроков.
-- Остальные же расы поддерживают примерное равенство.
-- Самым популярным предметом для покупки является "Book Of Legend",доля покупок этого предмета составляет огромных 0,76.. от общего числа покупок.
-- Скорее всего это связано по большей части с его низкой ценовой категорией,по сравнению с остальными предметами.
-- 2.Исходя из полученных данных об покупках игроков в каждой расе,можно сделать следующие выводы:
-- Большниство рас действительно поддерживают паритет необходимых покупок для прохождения игры. 
-- Но более остальных выделяется раса "Demon",в ней маленькое количество игроков,но при этом доля покупок значительно больше чем в остальных расах. 
-- Возможно это связано с тем что сама раса "Demon" намного труднее на старе чем остальные,и для неё требуется больше денежных вливаний. 



-- Наблюдается 907 покупок со стоймостью 0,относительно общего числа это транзакций,это достаточно маленькое число
-- Медианное значение стоимости тразнакций значительно ниже стандартного отклонения,что свидетельсвует о высокой вариантивности данных и наличии выбросов.
-- Большинство покупок совершается на относительно небольшие суммы,однако присуствуют редкие,но крупные транзакции,существенно увеличивающие разброс значений.
-- Самыми популярными предметами для покупки являются предметы под item_code 6010(Book of Legends) а именно 1.004.516,а также 271.875 у item_code 6011(Bag of Holding),
-- остальные значения кратно ниже, но есть 6012(Necklase of Wisdom) с 13828 транзакциями.

-- Наибольшее количество пользователей относятся к расе "Human"-а именно 6328 пользователей. 
-- Топ-2 и топ-3 расами являются "Hobbit" и "Orc" - 3648 и 3619 соотвественно.
-- Самой же мало численными расами явлюятся "Angel" и "Demon"- 1327 и 1229 пользователей соотвественно.
--Наибольшей долей пользователей что совершали внутриигровые покупки обладает раса "Human".
--Наименьшей же раса "Demon"
-- Из результата видно. Что наибольшая доля платящих игроков находится в расе "Demon".
-- Наименьшая же в расах "Elf" и "Angel"


