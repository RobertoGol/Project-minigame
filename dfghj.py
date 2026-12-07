import glob
import os
import pymupdf

output_dir = r"H:\Project\minigame\MD"
os.makedirs(output_dir, exist_ok=True)

pdf_files = glob.glob("*.pdf")
if not pdf_files:
  print("В текущей папке не найдено ни одного PDF-файла!")
  exit()

pdf_path = pdf_files[0]
print(f"Обрабатываю файл: {pdf_path}")

doc = pymupdf.open(pdf_path)

img_count = 0
for page_num in range(len(doc)):
  for img in doc.get_page_images(page_num):
    xref = img[0]
    pix = pymupdf.Pixmap(doc, xref)

    if pix.n - pix.alpha > 3:
      pix = pymupdf.Pixmap(pymupdf.csRGB, pix)

    img_count += 1
    save_path = os.path.join(
        output_dir, f"page_{page_num + 1:03d}_img_{img_count:03d}.png"
    )
    pix.save(save_path)

print(f"Готово! Сохранено {img_count} PNG-файлов в папку: {output_dir}")

# Автоматически открываем папку с результатом в Проводнике Windows
os.startfile(output_dir)
