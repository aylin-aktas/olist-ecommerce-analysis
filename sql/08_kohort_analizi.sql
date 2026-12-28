
/* =====================================================================
   08_kohort_analizi.sql
   Soru		 : Aynı ay ilk alışverişini yapan müşterilerin ne kadarı
               sonraki aylarda tekrar alışveriş yapıyor?
   Sonuç     : Bütün kohortlarda ve bütün aylarda %1'in altında.
               Kohortların çoğunda en yüksek oran 1. ayda.

   Sadece teslim edilen siparişler alındı.
   Müşteri: customer_unique_id olarak alındı.
   Kohort: ilk alışverişini aynı ay yapan müşteriler.
   Ay farkı: ilk alışveriş ayından sonra geçen takvim ayı (ilk ay = 0).
   Retention: kohorttan o ay alışveriş yapanların yüzdesi.
   ===================================================================== */

USE OlistDB;
GO

-- 1) Kohort tablosu
--    Sonuç: 93.358 müşteri.
DROP TABLE IF EXISTS #kohort;

WITH ilk AS (
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS ilk_siparis
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT f.customer_unique_id,
       DATEFROMPARTS(YEAR(f.ilk_siparis), MONTH(f.ilk_siparis), 1) AS kohort_ay,
       DATEDIFF(month, f.ilk_siparis, o.order_purchase_timestamp)  AS ay_farki
INTO #kohort
FROM ilk AS f
JOIN dbo.customers AS c
  ON f.customer_unique_id = c.customer_unique_id
JOIN dbo.orders AS o
  ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered';

SELECT COUNT(DISTINCT customer_unique_id) AS musteri_sayisi
FROM #kohort;

-- 2) Kohort büyüklükleri
--    Sonuç: En büyük kohort Kasım 2017 (7.060 müşteri).
--    2018 kohortları 5.878 ile 6.842 müşteri arasında.
--    2016 kohortları çok küçük (1, 262 ve 1 müşteri).
SELECT kohort_ay,
       COUNT(DISTINCT customer_unique_id) AS yeni_musteri
FROM #kohort
GROUP BY kohort_ay
ORDER BY kohort_ay;

-- 3) 1, 2, 3, 6 ve 12. ay retention (%)
--    2016 kohortları küçük olduğu için alınmadı. Verisi olmayan aylar NULL.
--    Sonuç: 1. ay oranı %0,18 ile %0,72 arasında. En yüksek Ekim 2017.
--    Kasım 2017 kohortunda 1. ay %0,57, 6. ay %0,11.
DECLARE @son_ay date =
    (SELECT DATEFROMPARTS(YEAR(MAX(order_purchase_timestamp)), MONTH(MAX(order_purchase_timestamp)), 1)
     FROM dbo.orders
     WHERE order_status = 'delivered');

SELECT kohort_ay,
       COUNT(DISTINCT customer_unique_id) AS musteri_sayisi,
       CASE WHEN DATEDIFF(month, kohort_ay, @son_ay) >= 1
            THEN CAST(100.0 * COUNT(DISTINCT CASE WHEN ay_farki = 1 THEN customer_unique_id END)
                      / COUNT(DISTINCT customer_unique_id) AS decimal(5,2)) END AS ay_1,
       CASE WHEN DATEDIFF(month, kohort_ay, @son_ay) >= 2
            THEN CAST(100.0 * COUNT(DISTINCT CASE WHEN ay_farki = 2 THEN customer_unique_id END)
                      / COUNT(DISTINCT customer_unique_id) AS decimal(5,2)) END AS ay_2,
       CASE WHEN DATEDIFF(month, kohort_ay, @son_ay) >= 3
            THEN CAST(100.0 * COUNT(DISTINCT CASE WHEN ay_farki = 3 THEN customer_unique_id END)
                      / COUNT(DISTINCT customer_unique_id) AS decimal(5,2)) END AS ay_3,
       CASE WHEN DATEDIFF(month, kohort_ay, @son_ay) >= 6
            THEN CAST(100.0 * COUNT(DISTINCT CASE WHEN ay_farki = 6 THEN customer_unique_id END)
                      / COUNT(DISTINCT customer_unique_id) AS decimal(5,2)) END AS ay_6,
       CASE WHEN DATEDIFF(month, kohort_ay, @son_ay) >= 12
            THEN CAST(100.0 * COUNT(DISTINCT CASE WHEN ay_farki = 12 THEN customer_unique_id END)
                      / COUNT(DISTINCT customer_unique_id) AS decimal(5,2)) END AS ay_12
FROM #kohort
WHERE kohort_ay >= '2017-01-01'
GROUP BY kohort_ay
ORDER BY kohort_ay;

-- 4) Aylara göre alışveriş yapan müşteri sayısı ve retention
--    Sonuç: En yüksek retention %0,72 (Ekim 2017, 1. ay, 31 müşteri).
--    19 kohortun 14'ünde en yüksek oran 1. ayda.

WITH buyukluk AS (
    SELECT kohort_ay,
           COUNT(DISTINCT customer_unique_id) AS kohort_musteri
    FROM #kohort
    GROUP BY kohort_ay
)
SELECT k.kohort_ay,
       k.ay_farki,
       b.kohort_musteri,
       COUNT(DISTINCT k.customer_unique_id) AS alisveris_yapan,
       CAST(100.0 * COUNT(DISTINCT k.customer_unique_id)
            / b.kohort_musteri AS decimal(5,2)) AS retention
FROM #kohort AS k
JOIN buyukluk AS b
  ON k.kohort_ay = b.kohort_ay
WHERE k.kohort_ay >= '2017-01-01'
GROUP BY k.kohort_ay, k.ay_farki, b.kohort_musteri
ORDER BY k.kohort_ay, k.ay_farki;
