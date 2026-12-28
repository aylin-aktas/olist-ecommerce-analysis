/* =====================================================================
   07_rfm_segmentasyonu.sql
   Soru      : Müşteriler son alışveriş zamanı, alışveriş sayısı ve
               harcamalarına göre hangi gruplara ayrılıyor? Cironun
               ne kadarını hangi grup getiriyor?
   Sonuç     : Cironun %42,2'si bir kez yüksek tutarda alışveriş yapıp
               ortalama 335 gündür gelmeyen müşterilerden geliyor.
               Tekrar alışveriş yapan müşterilerin ciro payı düşük.

   Sadece teslim edilen siparişler alındı.
   Müşteri: customer_unique_id olarak alındı.
   Referans tarihi: teslim edilen siparişler içindeki son sipariş tarihi.
   R (Recency)  : son alışverişten referans tarihine kadar geçen gün.
   F (Frequency): alışveriş sayısı. Aynı anda verilen siparişler
                  (bölünmüş sepet) tek alışveriş sayıldı.
   M (Monetary) : ürün fiyatlarının toplamı (kargo hariç), BRL.
   R ve M 1-5 arası puanlandı (NTILE, her puanda müşterilerin %20'si).
   F için müşterilerin çoğu tek alışveriş yaptığı için puan yerine
   "tek alışveriş / tekrar alışveriş" ayrımı kullanıldı.
   ===================================================================== */

USE OlistDB;
GO

-- 1) RFM tablosu
--    Sonuç: 93.358 müşteri için R, F, M değerleri hesaplandı. Geçici tabloya (#rfm) yazıldı.
DROP TABLE IF EXISTS #rfm;

DECLARE @referans_tarihi datetime2 =
    (SELECT MAX(order_purchase_timestamp)
     FROM dbo.orders
     WHERE order_status = 'delivered');

WITH musteri AS (
    SELECT c.customer_unique_id,
           MAX(o.order_purchase_timestamp)            AS son_siparis,
           COUNT(DISTINCT o.order_purchase_timestamp) AS alisveris_sayisi,
           SUM(i.price)                               AS toplam_harcama
    FROM dbo.orders AS o
    JOIN dbo.customers AS c
      ON o.customer_id = c.customer_id
    JOIN dbo.order_items AS i
      ON o.order_id = i.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT customer_unique_id,
       DATEDIFF(day, son_siparis, @referans_tarihi) AS recency_gun,
       alisveris_sayisi,
       toplam_harcama,
       NTILE(5) OVER (ORDER BY DATEDIFF(day, son_siparis, @referans_tarihi) DESC) AS r_skor,
       NTILE(5) OVER (ORDER BY toplam_harcama)                                     AS m_skor
INTO #rfm
FROM musteri;

SELECT COUNT(*) AS musteri_sayisi
FROM #rfm;

-- 2) R puanlarının sınırları
--    Sonuç: Her puanda yaklaşık 18.670 müşteri var.
--    R5: 0-92 gün, R4: 92-177 gün, R3: 177-268 gün,
--    R2: 268-382 gün, R1: 382-713 gün.
SELECT r_skor,
       COUNT(*)         AS musteri_sayisi,
       MIN(recency_gun) AS en_az_gun,
       MAX(recency_gun) AS en_cok_gun
FROM #rfm
GROUP BY r_skor
ORDER BY r_skor;

-- 2a) M puanlarının sınırları
--    Sonuç: M1: 0,85-39,90 BRL, M2: 39,90-69,90 BRL, M3: 69,90-109,90 BRL,
--    M4: 109,90-179,90 BRL, M5: 179,90-13.440 BRL.
SELECT m_skor,
       COUNT(*)                                     AS musteri_sayisi,
       CAST(MIN(toplam_harcama) AS decimal(10,2))   AS en_az_harcama,
       CAST(MAX(toplam_harcama) AS decimal(10,2))   AS en_cok_harcama
FROM #rfm
GROUP BY m_skor
ORDER BY m_skor;

-- 2b) F dağılımı
--    Sonuç: 93.358 müşterinin 90.793'ü tek alışveriş, 2.565'i tekrar
--    alışveriş yapmış. F puanı müşterileri ayırt etmediği için
--    segmentlerde "tek / tekrar alışveriş" ayrımı kullanıldı.
SELECT CASE WHEN alisveris_sayisi = 1 THEN N'Tek alışveriş'
            ELSE N'Tekrar alışveriş' END AS f_grup,
       COUNT(*) AS musteri_sayisi
FROM #rfm
GROUP BY CASE WHEN alisveris_sayisi = 1 THEN N'Tek alışveriş'
              ELSE N'Tekrar alışveriş' END;

-- 3) Segmentler
--    Segmentler yaygın RFM şablonundan Olist'e uyarlandı
--    (kaynak: R rfm paketi, https://cloud.r-project.org/web/packages/rfm/vignettes/rfm-introduction.html).
--    Sonuç: En kalabalık segment Kaybedilmiş (%36,1), ama ciro payı %14,2.
--    Kaybedilmek üzere, yüksek harcama segmenti müşterilerin %22,3'ü,
--    cironun %42,2'si; ortalama 335 gündür alışveriş yapmamış.
--    Yeni, yüksek harcama segmenti müşterilerin %15,6'sı, cironun %29,3'ü.
--    Tekrar alışveriş yapan iki segmentin müşteri payı %1,8 ve %0,9,
--    ciro payı %3,4 ve %1,7. 
WITH segment AS (
    SELECT *,
           CASE WHEN alisveris_sayisi > 1 AND r_skor >= 3 THEN N'1. Sadık'
                WHEN alisveris_sayisi > 1                 THEN N'2. Sadık ama uzaklaşan'
                WHEN r_skor >= 4 AND m_skor >= 4          THEN N'3. Yeni, yüksek harcama'
                WHEN r_skor >= 4                          THEN N'4. Yeni'
                WHEN m_skor >= 4                          THEN N'5. Kaybedilmek üzere, yüksek harcama'
                ELSE                                           N'6. Kaybedilmiş'
           END AS segment_adi
    FROM #rfm
)
SELECT segment_adi,
       COUNT(*) AS musteri_sayisi,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS decimal(5,1))                       AS musteri_orani,
       CAST(SUM(toplam_harcama) AS decimal(12,2))                                          AS ciro,
       CAST(100.0 * SUM(toplam_harcama) / SUM(SUM(toplam_harcama)) OVER () AS decimal(5,1)) AS ciro_payi,
       CAST(AVG(toplam_harcama) AS decimal(10,2))                                          AS ort_harcama,
       AVG(recency_gun)                                                                    AS ort_gun
FROM segment
GROUP BY segment_adi
ORDER BY segment_adi;
