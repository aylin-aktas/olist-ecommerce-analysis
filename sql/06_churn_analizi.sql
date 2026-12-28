/* =====================================================================
	06_churn_analizi.sql
	Soru      : Müşterilerin ne kadarı tekrar alışveriş yapmadan
				kaybedilmiş? İlk siparişteki teslimat, müşterinin
				geri dönmesiyle ilişkili mi?
	Sonuç :		Müşterilerin %59,1'i kaybedilmiş. İlk siparişteki geç
				teslim ile tekrar alım arasında anlamlı bir fark
				bulunmadı (5c).

	Sadece teslim edilen siparişler alındı.
	Müşteri: customer_unique_id olarak alındı.
	Referans tarihi: teslim edilen siparişler içindeki son sipariş tarihi.
	Churn eşiği: 180 gün olarak seçildi (4a'da veriyle desteklendi).
	Aynı anda verilen siparişler (bölünmüş sepet) ayrı sipariş sayıldı.

===================================================================== */
USE OlistDB;

-- 1) Müşteri tablosu:
--    Sonuç: Teslim edilmiş siparişi olan 93.358 müşteri var.
--    Müşteri başına sipariş sayısı 1 ile 15 arasında.

WITH musteri AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS ilk_siparis,
           MAX(o.order_purchase_timestamp) AS son_siparis,
           Count(DISTINCT o.order_id) AS siparis_sayisi,
           SUM(i.price)                    AS toplam_harcama
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id=c.customer_id
    JOIN dbo.order_items AS i
      ON o.order_id=i.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT COUNT(*)                AS musteri_sayisi,
       MIN(siparis_sayisi)     AS en_az_siparis,
       MAX(siparis_sayisi)     AS en_cok_siparis
FROM musteri;

-- 2) Alım sıklığı dağılımı :
--    Sonuç: 93.358 müşterinin 90.557'si 1 kez sipariş vermiş.
--    2 sipariş 2.573, 3 sipariş 181 müşteri; 4 ve üzeri sipariş
--    veren müşteri sayısı çok az. En fazla 15 sipariş, 1 müşteri.
WITH musteri AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS ilk_siparis,
           MAX(o.order_purchase_timestamp) AS son_siparis,
           Count(DISTINCT o.order_id) AS siparis_sayisi,
           SUM(i.price)                    AS toplam_harcama
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id=c.customer_id
    JOIN dbo.order_items AS i
      ON o.order_id=i.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT siparis_sayisi,
       COUNT(*) AS musteri_sayisi
FROM musteri
GROUP BY siparis_sayisi
ORDER BY siparis_sayisi;

-- 3) Müşteri başına ortalama sipariş sayısı
--    Sonuç: Müşteri başına ortalama 1,03 sipariş.

SELECT CAST(COUNT(DISTINCT o.order_id) * 1.0
            / COUNT(DISTINCT c.customer_unique_id) AS decimal(5,2)) AS ort_siparis
FROM dbo.orders AS o
JOIN dbo.customers AS c
  ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered';

-- 4) Churn oranı
--    Sonuç: 93.358 müşterinin 55.132'si son siparişinden sonra
--    180 günden fazla alışveriş yapmamış (%59,1).

DECLARE @referans_tarihi datetime2 =
    (SELECT MAX(order_purchase_timestamp)
     FROM dbo.orders
     WHERE order_status = 'delivered');

WITH musteri AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS ilk_siparis,
           MAX(o.order_purchase_timestamp) AS son_siparis,
           Count(DISTINCT o.order_id) AS siparis_sayisi,
           SUM(i.price)                    AS toplam_harcama
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id=c.customer_id
    JOIN dbo.order_items AS i
      ON o.order_id=i.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id)

SELECT COUNT(*) AS musteri_sayisi,
       SUM(CASE WHEN DATEDIFF(day, son_siparis , @referans_tarihi ) > 180
                THEN 1 ELSE 0 END) AS churn_musteri,
       CAST(100.0 * SUM(CASE WHEN DATEDIFF(day, son_siparis , @referans_tarihi ) > 180 THEN 1 ELSE 0 END)
            / COUNT(*) AS decimal(5,1)) AS churn_orani
FROM musteri;

-- 4a) Churn eşiği kontrolü: ilk ve ikinci sipariş arasındaki süre
--    Tekrar alan müşterilerin ikinci siparişini ilk siparişten kaç gün
--    sonra verdiğine bakıldı. Aynı anda verilen siparişler alınmadı.
--    Sonuç: İkinci kez alışveriş yapan 2.565 müşterinin yarısı ilk siparişinden sonraki 41 gün içinde geri gelmiş. 
--	  Geri gelenlerin %81,2'si bunu ilk 180 gün içinde yapmış.
WITH ilk AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS ilk_siparis
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
ikinci AS (
    SELECT f.customer_unique_id,
           f.ilk_siparis,
           MIN(o.order_purchase_timestamp) AS ikinci_siparis
    FROM ilk AS f
    JOIN dbo.customers AS c
      ON f.customer_unique_id = c.customer_unique_id
    JOIN dbo.orders AS o
      ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp > f.ilk_siparis
    GROUP BY f.customer_unique_id, f.ilk_siparis
),
fark AS (
    SELECT DATEDIFF(day, ilk_siparis, ikinci_siparis) AS gun
    FROM ikinci
)
SELECT COUNT(*) AS tekrar_alan,
       (SELECT DISTINCT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY gun) OVER ()
        FROM fark) AS medyan_gun,
       CAST(100.0 * SUM(CASE WHEN gun <= 90  THEN 1 ELSE 0 END) / COUNT(*) AS decimal(5,1)) AS ilk_90_gun,
       CAST(100.0 * SUM(CASE WHEN gun <= 180 THEN 1 ELSE 0 END) / COUNT(*) AS decimal(5,1)) AS ilk_180_gun,
       CAST(100.0 * SUM(CASE WHEN gun <= 365 THEN 1 ELSE 0 END) / COUNT(*) AS decimal(5,1)) AS ilk_365_gun
FROM fark;

-- 5) İlk siparişteki teslimat ve tekrar alım
--    Yalnızca ilk siparişi referans tarihinden en az 180 gün önce olan
--    müşteriler alındı.
--    Tekrar alım: ilk siparişten sonraki 180 gün içinde yeni sipariş.
--    İlk siparişle aynı anda verilen siparişler tekrar alım sayılmadı.
--    Bu nedenle müşteri sayıları 4. sorgudan farklıdır.
--    Sonuç: İlk siparişi geç teslim edilen 3.786 müşterinin 92'si (%2,4),
--    zamanında teslim edilen 52.132 müşterinin 1.474'ü (%2,8) ilk
--    siparişten sonraki 180 gün içinde tekrar sipariş vermiş.
GO
DECLARE @referans_tarihi datetime2 =
    (SELECT MAX(order_purchase_timestamp)
     FROM dbo.orders
     WHERE order_status = 'delivered');

WITH ilk AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS ilk_siparis
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
    HAVING MIN(o.order_purchase_timestamp) <= DATEADD(day, -180, @referans_tarihi)
),
tekrar AS (
    SELECT DISTINCT f.customer_unique_id
    FROM ilk AS f
    JOIN dbo.customers AS c
      ON f.customer_unique_id = c.customer_unique_id
    JOIN dbo.orders AS o
      ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >  f.ilk_siparis
      AND o.order_purchase_timestamp <= DATEADD(day, 180, f.ilk_siparis)
),
ilk_teslim AS (
    SELECT f.customer_unique_id,
           CASE WHEN CAST(o.order_delivered_customer_date AS date) > o.order_estimated_delivery_date
                THEN N'Geç' ELSE N'Zamanında' END AS ilk_teslimat
    FROM ilk AS f
    JOIN dbo.customers AS c
      ON f.customer_unique_id = c.customer_unique_id
    JOIN dbo.orders AS o
      ON c.customer_id = o.customer_id
     AND o.order_purchase_timestamp = f.ilk_siparis
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT it.ilk_teslimat,
       COUNT(DISTINCT it.customer_unique_id) AS musteri_sayisi,
       COUNT(DISTINCT t.customer_unique_id)  AS tekrar_alan,
       CAST(100.0 * COUNT(DISTINCT t.customer_unique_id)
            / COUNT(DISTINCT it.customer_unique_id) AS decimal(5,1)) AS tekrar_alim_orani
FROM ilk_teslim AS it
LEFT JOIN tekrar AS t
  ON it.customer_unique_id = t.customer_unique_id
GROUP BY it.ilk_teslimat;

-- 5a) Aynı anda birden fazla sipariş veren müşteriler
--    Sonuç: 265 müşterinin aynı saniyede verilmiş birden fazla siparişi var
--    (bölünmüş sepet).
WITH ayni_an AS (
    SELECT c.customer_unique_id,
           o.order_purchase_timestamp
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id, o.order_purchase_timestamp
    HAVING COUNT(DISTINCT o.order_id) > 1
)
SELECT COUNT(DISTINCT customer_unique_id) AS musteri_sayisi
FROM ayni_an;

-- 5b) İki grupta birden sayılan müşteriler
--    Sonuç: 13 müşterinin ilk anda verdiği siparişlerden biri geç, biri
--    zamanında teslim edilmiş; bu müşteriler iki grupta da sayıldı.
WITH ilk AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS ilk_siparis
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
    HAVING MIN(o.order_purchase_timestamp) <= DATEADD(day, -180, @referans_tarihi)
),
ilk_teslim AS (
    SELECT f.customer_unique_id,
           CASE WHEN CAST(o.order_delivered_customer_date AS date) > o.order_estimated_delivery_date
                THEN N'Geç' ELSE N'Zamanında' END AS ilk_teslimat
    FROM ilk AS f
    JOIN dbo.customers AS c
      ON f.customer_unique_id = c.customer_unique_id
    JOIN dbo.orders AS o
      ON c.customer_id = o.customer_id
     AND o.order_purchase_timestamp = f.ilk_siparis
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT COUNT(*) AS iki_grupta_olan
FROM (SELECT customer_unique_id
      FROM ilk_teslim
      GROUP BY customer_unique_id
      HAVING COUNT(DISTINCT ilk_teslimat) > 1) AS t;

-- 5c) İki oran farkı için z testi
--    H0: İlk siparişi geç ve zamanında teslim edilen müşterilerin
--        tekrar alım oranları eşit.
--    H1: Oranlar farklı (iki yönlü, alfa = 0,05, kritik değer 1,96).
--    Sayılar 5. sorgunun çıktısından alındı.
--    Sonuç: Geç grubunda tekrar alım %2,43, zamanında grubunda %2,83;
--    z = -1,43. |z| < 1,96 olduğu için H0 reddedilmedi;
--    oranlar arasında anlamlı fark bulunmadı.
DECLARE @n1 float = 3786,  @x1 float = 92;     -- Geç       (5. sorgunun çıktısından)
DECLARE @n2 float = 52132, @x2 float = 1474;   -- Zamanında (5. sorgunun çıktısından)
DECLARE @p1 float = @x1 / @n1,
        @p2 float = @x2 / @n2,
        @p  float = (@x1 + @x2) / (@n1 + @n2);

SELECT CAST(@p1 * 100 AS decimal(5,2)) AS gec_oran,
       CAST(@p2 * 100 AS decimal(5,2)) AS zamaninda_oran,
       CAST((@p1 - @p2) / SQRT(@p * (1 - @p) * (1/@n1 + 1/@n2)) AS decimal(5,2)) AS z_degeri;
