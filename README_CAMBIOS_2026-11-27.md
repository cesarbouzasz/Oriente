# Cambios funcionales — 27/11/2026

## Correcciones y mejoras

- Todas las banderas de idioma se dibujan como banderas rectangulares independientes para evitar que Windows dependa de fuentes emoji. Galego utiliza una bandera gallega blanca con banda diagonal azul.
- Pruebas psicopedagógicas: selección de alumno, instrumento, área, resultado, observaciones y guardado en la tabla de evaluaciones.
- Informes y dictámenes: selección de ficha, título, texto del orientador y creación de una versión documental vinculada.
- Los documentos vinculados aparecen en la ficha del alumno con tipo, estado y versión, y se pueden abrir para consultar sus datos.
- Tipos de sesión: alta, edición y borrado de tipos existentes, duración, confidencialidad y recordatorios.
- Fichas de alumnos: nacimiento, curso/grupo, tutores legales, contactos, necesidades, fortalezas, adaptaciones, seguimiento, notas del orientador y fotografía.
- Fichas de centros: código, dirección, contacto, persona de referencia, servicios, observaciones y logo/fotografía.

## Instalación

Descomprime este ZIP directamente sobre la raíz del repositorio `Oriente`, acepta sustituir archivos y ejecuta GitHub Actions. El SDK Flutter/Dart no está disponible en este entorno para ejecutar `flutter analyze`; la validación final debe hacerse en Actions.
