# İZ mimarisi

Uygulama, dosya türlerine veya ekranlara göre değil kullanıcı özelliklerine göre
düzenlenir.

```text
lib/
├── core/                 # Özelliklerden bağımsız tema, ağ ve yayın ayarları
├── features/
│   ├── books/            # Kitap arama, öneri, kapak ve detayları
│   ├── catalog/          # Film, dizi ve tiyatro kataloğu
│   ├── discover/         # Özellikler arası keşfet akışı
│   ├── journal/          # Arşiv, ilerleme, takvim, istatistik ve bildirim
│   └── settings/         # Uygulama bilgileri ve kullanıcıya açık belgeler
└── main.dart             # Uygulamanın başlangıç ve bağımlılık kurulum noktası
```

## Neden film, dizi ve tiyatro aynı özellikte?

Bu üç içerik türü aynı katalog sözleşmesini, arama akışını, afiş bileşenlerini ve
detay davranışını kullanır. Ayrı klasörlerde aynı kodu çoğaltmak yerine
`CatalogKind` ve `MediaType` ile türleri açıkça ayırmak, bir düzeltmenin tümüne
güvenli biçimde uygulanmasını sağlar.

## Bağımlılık yönü

- `core`, hiçbir özellik klasörüne bağlı değildir.
- Özellikler ortak altyapıyı `core` üzerinden kullanır.
- Günlük, kitap ve katalog modellerini arşiv kaydına dönüştürür.
- Keşfet, kitap ve katalog özelliklerini bir araya getirir; veri kurallarını
  yeniden yazmaz.
- `main.dart`, gerçek bağımlılıkları oluşturur ve uygulamaya verir.

Yeni kod, ilgili özellik klasörüne eklenmelidir. Birden fazla özelliğin gerçekten
paylaştığı ve ürün anlamı taşımayan parçalar ancak o zaman `core` içine alınır.
