/* =====================================================================
   09_clv_analizi.sql
   Soru		 : Bir müşteri bugüne kadar ortalama ne kadar harcamış?
               RFM segmentleri arasında fark var mı?
   Sonuç     : Müşteri başına ortalama harcama 141,62 BRL.
               Tekrar alışveriş yapanlarda 264,69, tek alışveriş
               yapanlarda 138,14 BRL.

   Sadece teslim edilen siparişler alındı.
   Müşteri: customer_unique_id olarak alındı.
   Harcama: ürün fiyatlarının toplamı (kargo hariç), BRL.
   Aynı anda verilen siparişler tek alışveriş sayıldı (07 ile aynı).
   CLV = ortalama alışveriş tutarı x müşteri başına alışveriş sayısı
   Geçmiş harcamadan hesaplandı, tahmin içermiyor.
   ===================================================================== */

USE OlistDB;
GO

-- 1) Müşteri tablosu
--    Sonuç: 93.358 müşteri, 96.211 alışveriş, 13.221.498,11 BRL ciro.
DROP TABLE IF EXISTS #musteri;

DECLARE @referans_tarihi datetime2 =
    (SELECT MAX(order_purchase_timestamp)
     FROM dbo.orders
     WHERE order_status = 'delivered');

SELECT c.customer_unique_id,
       COUNT(DISTINCT o.order_purchase_timestamp) AS alisveris_sayisi,
       SUM(i.price)                               AS toplam_harcama,
       DATEDIFF(day, MAX(o.order_purchase_timestamp), @referans_tarihi) AS recency_gun
INTO #musteri
FROM dbo.orders AS o
JOIN dbo.customers AS c
  ON o.customer_id = c.customer_id
JOIN dbo.order_items AS i
  ON o.order_id = i.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id;

SELECT COUNT(*)              AS musteri_sayisi,
       SUM(alisveris_sayisi) AS alisveris_sayisi,
       SUM(toplam_harcama)   AS toplam_ciro
FROM #musteri;

-- 2) Genel CLV
--    Sonuç: 137,42 BRL x 1,031 alışveriş = 141,62 BRL.
WITH ozet AS (
    SELECT SUM(toplam_harcama) / SUM(alisveris_sayisi) AS ort_tutar,
           1.0 * SUM(alisveris_sayisi) / COUNT(*)      AS ort_siklik
    FROM #musteri
)
SELECT CAST(ort_tutar AS decimal(10,2))              AS ort_alisveris_tutari,
       CAST(ort_siklik AS decimal(6,3))              AS ort_alisveris_sayisi,
       CAST(ort_tutar * ort_siklik AS decimal(10,2)) AS clv
FROM ozet;

-- 3) Tek ve tekrar alışveriş yapanlarda CLV
--    Sonuç: Tekrar alışveriş 264,69 BRL (2.565 müşteri), tek alışveriş 138,14 BRL.
--    Tekrar alışverişte ortalama tutar daha düşük (125,31 ve 138,14 BRL).
--    Fark alışveriş sayısından geliyor (2,11 ve 1,00).
SELECT CASE WHEN alisveris_sayisi = 1 THEN N'Tek alışveriş'
            ELSE N'Tekrar alışveriş' END AS f_grup,
       COUNT(*)                                                             AS musteri_sayisi,
       CAST(SUM(toplam_harcama) / SUM(alisveris_sayisi) AS decimal(10,2))   AS ort_alisveris_tutari,
       CAST(1.0 * SUM(alisveris_sayisi) / COUNT(*) AS decimal(6,2))         AS ort_alisveris_sayisi,
       CAST(SUM(toplam_harcama) / COUNT(*) AS decimal(10,2))                AS clv
FROM #musteri
GROUP BY CASE WHEN alisveris_sayisi = 1 THEN N'Tek alışveriş'
              ELSE N'Tekrar alışveriş' END;

-- 4) R ve M puanları (07'deki gibi)
DROP TABLE IF EXISTS #puan;

SELECT customer_unique_id,
       alisveris_sayisi,
       toplam_harcama,
       NTILE(5) OVER (ORDER BY recency_gun DESC) AS r_skor,
       NTILE(5) OVER (ORDER BY toplam_harcama)   AS m_skor
INTO #puan
FROM #musteri;

-- 5) Segmentler (07'deki gibi)
DROP TABLE IF EXISTS #segment;

SELECT customer_unique_id,
       alisveris_sayisi,
       toplam_harcama,
       m_skor,
       CASE WHEN alisveris_sayisi > 1 AND r_skor >= 3 THEN N'1. Sadık'
            WHEN alisveris_sayisi > 1                 THEN N'2. Sadık ama uzaklaşan'
            WHEN r_skor >= 4 AND m_skor >= 4          THEN N'3. Yeni, yüksek harcama'
            WHEN r_skor >= 4                          THEN N'4. Yeni'
            WHEN m_skor >= 4                          THEN N'5. Kaybedilmek üzere, yüksek harcama'
            ELSE                                           N'6. Kaybedilmiş'
       END AS segment_adi
INTO #segment
FROM #puan;

-- 6) Segmentlere göre CLV ve ciro payı
--    Sonuç: Ciro payı en yüksek segment "Kaybedilmek üzere, yüksek harcama" (%42,2).
--    İkinci sırada "Yeni, yüksek harcama" var (%29,4).
--    Tekrar alışveriş yapan iki segmentin toplam ciro payı %5,1.
--    Puan sınırındaki eşit değerler yüzünden müşteri sayıları 07'den birkaç kişi farklı.
SELECT segment_adi,
       COUNT(*)                                                             AS musteri_sayisi,
       CAST(SUM(toplam_harcama) / SUM(alisveris_sayisi) AS decimal(10,2))   AS ort_alisveris_tutari,
       CAST(1.0 * SUM(alisveris_sayisi) / COUNT(*) AS decimal(6,2))         AS ort_alisveris_sayisi,
       CAST(SUM(toplam_harcama) / COUNT(*) AS decimal(10,2))                AS clv,
       CAST(SUM(toplam_harcama) AS decimal(12,2))                           AS ciro,
       CAST(100.0 * SUM(toplam_harcama)
            / SUM(SUM(toplam_harcama)) OVER () AS decimal(5,1))             AS ciro_payi
FROM #segment
GROUP BY segment_adi
ORDER BY segment_adi;

-- 7) M puanına göre CLV ve ciro payı (5 = en çok harcayan %20)
--    Sonuç: En çok harcayan %20'nin ciro payı %56,6, en az harcayan %20'nin %3,6.
SELECT m_skor,
       COUNT(*)                                                 AS musteri_sayisi,
       CAST(SUM(toplam_harcama) / COUNT(*) AS decimal(10,2))    AS clv,
       CAST(100.0 * SUM(toplam_harcama)
            / SUM(SUM(toplam_harcama)) OVER () AS decimal(5,1)) AS ciro_payi
FROM #segment
GROUP BY m_skor
ORDER BY m_skor;
