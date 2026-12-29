# Tahap 1: Buat database baru, schema raw di postgre

```sql
create database if not exists dbt_assign25;
create schema if not exists raw;

--tahap raw, tetap masukkan seluruh kolom, walau ada yg nanti tidak dipakai
create table raw.customers(
    customer_id text,
    customer_unique_id text,
    customer_zip_code_prefix text,
    customer_city text,
    customer_state text
);

create table raw.orders(
    order_id text,
    customer_id text,
    order_status text,
    order_purchase_timestamp text,
    order_approved_at text,
    order_delivered_carrier_date text,
    order_delivered_customer_date text,
    order_estimated_delivery_date text
);

create table raw.order_items(
    order_id text,
    order_item_id text,
    product_id text,
    seller_id text,
    shipping_limit_date text,
    price text,
    freight_value text
);

create table raw.product_category_translation(
    product_category_name text,
    product_category_name_english text
);

create table raw.sellers(
    seller_id text,
    seller_zip_code_prefix text,
    seller_city text,
    seller_state text
);

create table raw.payments(
    order_id text,
    payment_sequential text,
    payment_type text,
    payment_installments text,
    payment_value text
);

create table raw.reviews(
    review_id text,
    order_id text,
    review_score text,
    review_comment_title text,
    review_comment_message text,
    review_creation_date text,
    review_answer_timestamp text
);

create table raw.products(
    product_id text,
    product_category_name text,
    product_name_length text,
    product_description_length text,
    product_photos_qty text,
    product_weight_g text,
    product_length_cm text,
    product_height_cm text,
    product_width_cm text
);
```

## Penyesuaian dataset sebelum import dan lakukan import setelahnya

Sebelum data source diimpor, ada perbaikan terkait encoding error (mojibake) atas notasi/huruf tertentu misal data source "olist_order_reviews_dataset.csv" maka kita adjust di pandas

```python
import csv
import re
import pandas as pd
import ftfy

# 1. Baca file mentah
df = pd.read_csv('olist_order_reviews_dataset.csv', engine='python')

def bersihkan_total(teks):
    #isinstance(teks, str) artinya: "Apakah isi dari teks adalah sebuah string (tulisan)?"
    #jika salah maka masukkan ke conversi dibawahnya, jika benar maka kembalikan/return apa adanya
    if not isinstance(teks, str):
        return teks
    # Perbaiki mojibake (ParabÃ©ns -> Parabéns)
    teks = ftfy.fix_text(teks)
    # Hapus tanda kutip ganda dan backslash yang merusak struktur CSV
    # backlash biasanya terjadi krna salah ketik user krna tombol dekat "enter",
    # atau krena data dari API format JSON yg belum dibersihkan atau user nakal (injection)
    # padahal di dunia komputer: kombinasi \" (backslash diikuti kutip) punya arti khusus:
    #"Jangan anggap tanda kutip ini sebagai penutup kolom, anggap saja sebagai bagian dari tulisan biasa!"
    #akibatnya yg akan masuk ke kolom yg bukan tempatnya
    teks = teks.replace('"', '').replace('\\', '')
    # Ganti SEMUA jenis enter, tab, dan karakter kontrol tersembunyi dengan spasi biasa
    teks = re.sub(r'[\r\n\t\x00-\x1f\x7f-\x9f\u2028\u2029]+', ' ', teks)
    return teks.strip()

# 2. Terapkan ke semua kolom yg berbasis teks (bertipe obejct, string),
# .columns   ambil nama kolom terkait dan simpan ke list
kolom_teks = df.select_dtypes(include=['object', 'string']).columns
for col in kolom_teks:
# disini, fungsi dipanggil dengan parameternya (teks) sudah dialihkan ke .apply()
    df[col] = df[col].apply(bersihkan_total)

# 3. Simpan ke file baru dengan nama berbeda agar tidak tertukar
df.to_csv(
    'olist_order_reviews_clean.csv',
    index=False,
    encoding='utf-8',
    quoting=csv.QUOTE_ALL
)

```
Saatnya "lakukan import" dengan cara klik kanan pada masing2 table raw dan pilih data source terkait (untuk table raw review pakai dataset yg telah diperbaiki: olist_order_reviews_clean.csv)

# Tahap 2: Buat struktur dasar
tanpa docker, maka di terminal bisa pakai `dbt_init` maka folder terkait akan otomatis created, tapi ketika pakai docker kita akan buat secara manual karena: 
- Docker belum punya `dbt` sebelum `Dockerfile` di-build
- Ketika pakai `dbt init` sering tercipta file `example` yg tidak diperlukan, posisi file juga tidak tidak bisa di-custom (default)
- Lebih bersih dan rapi
lalu input di terminal

```bash
cd ~/assignmentD25_DE16_DBT_Docker_Self-Learning
mkdir -p profiles dbt_project/models/staging dbt_project/models/marts
touch .env .env.example .gitignore compose.yml Dockerfile profiles/profiles.yml dbt_project/dbt_project.yml
```

# Tahap 3: Lakukan set up awal
silahkan lihat kode di masing-masing file terkait.
catatan:
- Buat file baru `dbt_project/packages.yml` isi berikut:
```yaml
packages:
  - package: dbt-labs/dbt_utils
    version: "1.3.0"
```
lalu install dengan input di terminal kode berikut:
```bash
docker compose run --rm dbt dbt deps
```

- untuk `dbt_project/target/`, `dbt_project/dbt_packages/`, `dbt_project/logs/` dikecualikan karena bukan data source melainkan data hasil kompilasi, dependensi eksternal, dan catatan aktivitas lokal yang tidak perlu disimpan di github ini. 
- Sedangkan `.env` di masukkan juga ke `.gitignore` karena kredensial di neon ku, jadi silahkan pakai versi neon kalian dengan cara `.env.example` silahkan dihapus kata `.example` nya lalu isi data didalamnya diambil dari data neon akun-mu
- untuk `compose.yml` karena kita pakai Neon untuk servernya, maka hanya service dbt, tanpa db lokal | kalo ingin ubah nama di image docker, maka tambahkan data `name` dan `image` | pakai  `pull_policy: never` agar tidak pulling lagi dari docker hub
- untuk `profiles.yml` karena pakai server Neon, maka Wajib pakai `sslmode: require`

# Tahap 4: Build image dan uji koneksi ke Neon
```bash
# 1. Build image dbt pertama kali
docker compose build
# 2. Uji koneksi dari container Docker ke Neon
docker compose run --rm dbt dbt debug
```
Penjelasan:
- `dbt` yang pertama = nama service di dalam compose.yaml (services: dbt:). Ini memberitahu Docker Compose container mana yang mau dijalankan.
- `dbt` yang kedua = perintah CLI (command) yang dijalankan di dalam container tersebut, lalu diikuti subcommand debug.

# Tahap 5: Isi models 
lihat kode di tiap file terkait

# Tahap 6: Bangun dengan dbt build
```bash
#Validasi syntax & YAML dulu (tanpa menyentuh database Neon):
docker compose run --rm dbt dbt parse
# Verifikasi: Tidak ada error YAML atau ref()/source() yang salah ketik.

#dbt build (sekali jalan): setiap model dijalankan lalu langsung dites sebelum lanjut ke model berikutnya 
#(misalnya staging jalan → dites → kalau lolos baru lanjut ke intermediate → marts). 
#Kalau ada test yang gagal di hulu, model di hilir otomatis di-skip supaya data yang bermasalah 
#tidak ikut masuk ke tabel marts.
docker compose run --rm dbt dbt build 
#Verifikasi: Di akhir output tertulis Completed successfully dengan ringkasan PASS=... WARN=0 ERROR=0 SKIP=0.
# Docker baru membuat dan menyalakan container sementara dari service dbt untuk menjalankan perintah tersebut, 
# lalu menghapusnya lagi begitu proses selesai karena ada flag --rm.
```
ini tangkapan layar jika berhasil
`dbt build` is successful
![dbt build is successful](dbt_build_done.png)
output in dbeaver is successful
![dbeaver is successful](dbeaver_done.png)