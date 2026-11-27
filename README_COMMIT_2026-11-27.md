# Paquete de commit — Cercano Oriente — 27/11/2026

Este paquete contiene todos los archivos fuente y configuración actualmente disponibles en el workspace, incluyendo las mejoras realizadas hoy.

## Cómo instalarlo

1. Descarga este ZIP.
2. Descomprímelo directamente sobre la raíz local del repositorio `Oriente`.
3. Acepta sustituir los archivos existentes.
4. No borres archivos que ya existan en el repositorio y no estén incluidos en el ZIP, especialmente las carpetas nativas `android`, `windows` o `macos` si tu copia local ya las contiene.
5. En GitHub Desktop revisa los cambios, escribe un mensaje como `feat: preferencias visuales y fotos de fichas`, haz **Commit to main** y después **Push origin**.

## Incluye

- Preferencias SQLCipher de fondo, texto, tipografía y tamaño.
- Migración automática de bases antiguas.
- Tema dinámico del dashboard.
- Banderas de idiomas, con bandera gallega dibujada para Galego.
- Fotos/logos locales persistidos para alumnos y centros.
- Dashboard premium, agenda, fichas, módulos de evaluación/coordinación, configuración, auditoría, backups, documentos y firma.
- Workflow de GitHub Actions disponible en `.github/workflows/build-platforms.yml`.

## Comprobación en GitHub Actions

```text
flutter pub get
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release
```

Este entorno no dispone actualmente del SDK Flutter/Dart, por lo que la validación de compilación debe ejecutarse en GitHub Actions.
