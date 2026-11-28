# Fase 1 — Windows portable, CRUD, búsqueda e importación

## Implementado

- Servicio de almacenamiento portable con carpetas `CercanoOrienteData/bases`, `fotos`, `documentos`, `temporales`, `backups` y `exportaciones`.
- CRUD de centros: crear, editar y eliminar con confirmación.
- CRUD de alumnos: crear, editar y eliminar conservando el UUID y los documentos vinculados.
- IDs UUID visibles de alumnos y centros.
- Búsqueda por ID, nombre, curso, notas y dirección.
- Importación revisable de DOCX, ODT, XLSX, TXT, Markdown y CSV.
- Detección de campos con confianza y origen antes de guardar.
- Asociación de datos importados a una ficha de alumno.
- Exportación PDF y Markdown existente con ID de persona incluido.

## Pendiente de la siguiente fase

- Generación real de DOCX, ODT y XLSX.
- Extracción de texto PDF y OCR para PDFs escaneados.
- Copia automática de fotos/documentos al almacenamiento portable y resolución de rutas relativas en todos los widgets.
- Filtros avanzados por centro, grupo, estado, nivel de atención y fecha.
- Backups rotativos y cifrado de adjuntos.

## Instalación

Descomprime el ZIP sobre la raíz del repositorio `Oriente`, acepta sustituir archivos y ejecuta en GitHub Actions:

```text
flutter pub get
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release
```
