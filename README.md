# Olist E-Ticaret Analizi: Satış, Teslimat ve Müşteri Memnuniyeti

> **Durum:** Devam ediyor

**English summary:** SQL Server analysis of ~100k orders from Olist, a Brazilian e-commerce marketplace (2016–2018). The project explores sales performance, delivery delays and their effect on customer satisfaction. It also covers churn, RFM segments, cohort retention and customer lifetime value (CLV).

## Proje Hakkında

Bu projede Brezilya'daki Olist e-ticaret pazaryerine ait, herkese açık ve anonimleştirilmiş yaklaşık 100 bin siparişlik veri setini SQL Server üzerinde analiz ediyorum.

**Ana soru:** Teslimat gecikmeleri müşteri memnuniyetini ne kadar etkiliyor ve şirket bu konuda ne yapabilir?

## Veri Seti

- **Kaynak:** [Brazilian E-Commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
- **Lisans:** CC BY-NC-SA 4.0
- **Kapsam:** 99.441 sipariş, 4 Eylül 2016 – 17 Ekim 2018
- **Kullanılan tablolar:** siparişler, sipariş kalemleri, ödemeler, yorumlar, müşteriler, ürünler, satıcılar, kategori çevirisi

## Araçlar

- SQL Server / SSMS (T-SQL)
- Power BI (planlanıyor)

## Proje Yapısı

| Dosya | İçerik |
|---|---|
| `sql/01_veri_yukleme.sql` | Tabloların oluşturulması ve CSV dosyalarının yüklenmesi |
| `sql/02_veriyi_tanima.sql` | Veriyi tanıma ve veri kalitesi kontrolleri |
| `sql/03_bekleyen_siparisler.sql` | Teslim edilmemiş siparişler için gecikmeye göre öncelik raporu |
| `sql/04_teslimat_ve_memnuniyet.sql` | Teslimat gecikmesinin müşteri puanına etkisi |
| `sql/05_satis_performansi.sql` | Aylık satışlar, kategori cirosu ve ortalama sipariş tutarı |
| `sql/06_churn_analizi.sql` | Kaybedilen müşteri (churn) oranı, tekrar alım ve ilk siparişteki teslimatın geri dönüşle ilişkisi |
| `sql/07_rfm_segmentasyonu.sql` | RFM puanları ile müşteri segmentasyonu ve segmentlerin ciro payı |
| `sql/08_kohort_analizi.sql` | İlk alışveriş ayına göre müşterilerin sonraki aylarda tekrar alışveriş oranı |
| `sql/09_clv_analizi.sql` | Müşteri başına ortalama harcama (CLV) ve segmentlere göre karşılaştırma |

## Veriyi Tanıma: İlk Bulgular

- Siparişlerin %97'si teslim edilmiş. Teslimat analizinde yalnızca teslim edilen siparişler kullanıldı.
- 96.096 benzersiz müşteri var; bunların 2.997'si birden fazla sipariş vermiş (%3,1). Tekrar alım oranı düşük.
- Siparişlerin %90,1'i tek ürünlü.
- Ödemelerin %73,9'u kredi kartıyla, %19,0'u boleto ile yapılmış. Kredi kartında ortalama taksit 3,5.
- Yorumların %57,8'i 5 puan, %11,5'i 1 puan.

## Bekleyen Siparişler Raporu

- Veride 1.729 açık sipariş görünüyor (kargoda 1.107, faturalanmış 314, hazırlanıyor 301, oluşturulmuş 5, onaylanmış 2).
- Hepsinin söz verilen teslim tarihi geçmiş ve ortalama 310–579 gündür bekliyor. Kargodaki siparişlerin 1.106'sı ortalama 290 gün gecikmeli.
- Bu siparişler büyük olasılıkla güncellenmemiş eski kayıtlar. Rapor, referans tarihi `GETDATE()` ile değiştirilerek canlı veride günlük olarak kullanılabilir.

## Teslimat ve Memnuniyet Raporu 

- Teslim edilen siparişlerin %6,8'i söz verilen tarihten sonra ulaştı.
- Geç teslim edilen siparişlerin ortalama puanı 2,27, zamanında teslim edilenlerin 4,29.
- Geç teslimlerde yorumların %53,7'si 1 puan; zamanında teslimlerde bu oran %6,6.
- Gecikme uzadıkça ortalama puan düşüyor: 1-5 gün geç 2,99, 6-15 gün geç 1,75, 15 günden fazla geç 1,73.

## Satış Performansı

- 2016'da çok az sipariş var; düzenli veri Ocak 2017 – Ağustos 2018 arasında.
- En yüksek ay Kasım 2017: 7.289 sipariş, 987.765 BRL ciro.
- En çok ciroyu health_beauty (1.233.132 BRL) getiriyor. En çok sipariş alan bed_bath_table (9.272 sipariş) ciroda 3. sırada.
- Teslim edilen 96.478 siparişte ortalama sipariş tutarı 137,04 BRL.

## Churn Analizi

- Teslim edilmiş siparişi olan 93.358 müşterinin 90.557'si yalnızca 1 kez sipariş vermiş; müşteri başına ortalama 1,03 sipariş.
- Son siparişinden sonra 180 günden uzun süre alışveriş yapmayan müşteri kaybedilmiş (churn) sayıldı. Bu tanıma göre müşterilerin %59,1'i kaybedilmiş.
- 180 günlük eşik veriyle kontrol edildi: Tekrar alışveriş yapan 2.565 müşterinin yarısı ilk 41 gün içinde, %81,2'si ilk 180 gün içinde geri dönmüş. Bu nedenle 180 günü geçen müşterinin geri dönme ihtimali düşük kabul edildi.
- İlk siparişi geç teslim edilen müşterilerde 180 gün içinde tekrar alım %2,4, zamanında teslim edilenlerde %2,8. İki oran farkı için yapılan z testinde fark anlamlı bulunmadı (z = -1,43; alfa = 0,05).

## RFM Segmentasyonu

Müşterileri son alışveriş zamanı (R), alışveriş sayısı (F) ve toplam harcamaya (M) göre gruplara ayırdım. Gruplar, yaygın kullanılan bir RFM şablonundan Olist'e uyarlandı ([rfm R paketi](https://cloud.r-project.org/web/packages/rfm/vignettes/rfm-introduction.html)).

- Müşterilerin neredeyse tamamı (93.358 müşterinin 90.793'ü) yalnızca bir kez alışveriş yapmış. Bu yüzden müşterileri alışveriş sayısına göre puanlamak yerine "bir kez alan" ve "tekrar alan" diye ikiye ayırdım.
- Ciroyu en çok getiren grup, bir kez yüksek tutarda alışveriş yapıp bir daha gelmeyen müşteriler. Bu müşteriler toplam müşterilerin %22,3'ü ama cironun %42,2'sini getiriyor. Ortalama 335 gündür alışveriş yapmıyorlar.
- Son birkaç ay içinde bir kez yüksek tutarda alışveriş yapan müşteriler, müşterilerin %15,6'sı ve cironun %29,3'ü. Bu müşteriler yakın zamanda geldiği için ikinci kez alışveriş yapmaya teşvik edilebilir.
- Tekrar alışveriş yapan müşteriler toplam müşterilerin %3'ünden az, cirodaki payları da %5 civarında.

## Kohort Analizi

Müşterileri ilk alışveriş yaptıkları aya göre grupladım ve sonraki aylarda yüzde kaçının tekrar alışveriş yaptığına baktım. 2016'da çok az müşteri olduğu için 2017'den başladım.

- Tekrar alışveriş oranı bütün gruplarda ve bütün aylarda %1'in altında.
- En yüksek oran %0,72. Ekim 2017'de ilk alışverişini yapan 4.328 müşterinin 31'i bir sonraki ay tekrar alışveriş yapmış.
- En çok yeni müşteri Kasım 2017'de gelmiş (7.060). Bir sonraki ay bu müşterilerin %0,57'si tekrar alışveriş yapmış.
- İlk alışverişle aynı ay içinde yapılan tekrar alışverişler bu oranlara dahil edilmedi.

## CLV Analizi

CLV'yi ortalama alışveriş tutarı ile müşteri başına alışveriş sayısını çarparak hesapladım. Hesaplamada müşterilerin veri setindeki geçmiş alışverişlerini kullandım.

- Müşteri başına ortalama harcama 141,62 BRL.
- Tekrar alışveriş yapanlarda 264,69 BRL, bir kez alışveriş yapanlarda 138,14 BRL.
- Tekrar alışveriş yapanlar her alışverişte ortalama 125,31 BRL harcamış. Alışveriş sayıları fazla olduğu için toplam harcamaları daha yüksek.
- En çok harcayan %20'lik grup cironun %56,6'sını getiriyor.
- Yakın zamanda bir kez yüksek tutarda alışveriş yapan müşterilere ikinci alışveriş için kupon ya da hatırlatma gönderilebilir.

## Veri Kalitesi Notları

- Sipariş kalemleri ve ödemeler tablolarında bir sipariş birden fazla satırda geçebiliyor. Sipariş sayarken `COUNT(DISTINCT order_id)` kullanıldı.
- Ürün satırı olmayan 775 siparişin 767'si iptal edilmiş ya da stokta olmayan siparişler.
- 610 ürünün kategorisi boş.
- 8 sipariş teslim edilmiş görünüyor ama teslim tarihi boş; teslimat analizinde dışarıda bırakıldı.
- 1 teslim edilmiş siparişin ödeme kaydı yok.

## Projeyi Çalıştırma

1. Veri setini Kaggle'dan indirip CSV dosyalarını bir klasöre çıkarın.
2. SQL Server'da `OlistDB` adında yeni ve boş bir veritabanı oluşturun. (Yükleme dosyası aynı adlı tabloları silip yeniden kurar.)
3. `sql/01_veri_yukleme.sql` dosyasındaki `C:\data\olist` yolunu kendi klasörünüzle değiştirip çalıştırın.
4. Diğer dosyaları numara sırasıyla çalıştırın.
