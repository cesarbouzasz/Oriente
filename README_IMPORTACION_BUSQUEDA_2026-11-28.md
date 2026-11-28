# Importación multiformato, búsqueda e IDs

## Implementado

- Exportación existente de fichas e informes a PDF y Markdown.
- Importación local de DOCX, ODT y XLSX mediante lectura de sus estructuras XML internas.
- Importación de TXT, MD y CSV.
- Revisión previa con campo, valor detectado, origen y porcentaje de confianza antes de guardar.
- Asociación de los datos revisados a una ficha de alumno.
- Identificadores UUID únicos para alumnos/personas y centros, visibles en las fichas y en PDF/Markdown.
- Búsqueda por ID, nombre, curso, notas y dirección.
- Vinculación y consulta de documentos de informes desde cada ficha.

## Limitación importante

La extracción automática de texto de PDF todavía no está activada en esta entrega: el paquete `pdf` se usa para generar PDF, no para leer texto. El PDF se puede adjuntar como documento, pero debe revisarse manualmente hasta incorporar un extractor PDF nativo validado para Windows y Android.

La exportación DOCX/ODT/XLSX todavía requiere una fase adicional de generadores ZIP/XML. Las plantillas DOCX/ODT/XLSX se pueden registrar y los documentos DOCX/ODT/XLSX se pueden leer para proponer campos.

## Instalación

Descomprime el ZIP sobre la raíz del repositorio, acepta sustituir archivos, haz commit/push y ejecuta `flutter analyze`, `flutter test`, `flutter build windows --release` y `flutter build apk --release` en GitHub Actions.
