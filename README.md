# StructSense — модель C4 (ЛР № 8, «Проєктування інформаційних систем»)

Архітектура інформаційної системи моніторингу стану конструкцій мостів та будівель за вібраційними та тензометричними датчиками, описана моделлю C4 у Structurizr DSL.

**Автор:** Максимишин Л.В., група ОІ-32, НУ «Львівська політехніка»

## Вміст

| Файл | Опис |
| --- | --- |
| `workspace.dsl` | Модель і подання Structurizr DSL (джерело всіх діаграм) |
| `diagrams/01-system-context.png` | Діаграма системного контексту |
| `diagrams/02-containers.png` | Діаграма контейнерів |
| `diagrams/03-components.png` | Діаграма компонентів контейнера «Сервіс моніторингу» |
| `diagrams/04-dynamic-UC04.png` | Динамічна діаграма UC-04 |
| `diagrams/05-deployment-production.png` | Діаграма розгортання, середовище Production |

## Як переглянути модель

```bash
docker pull structurizr/structurizr
docker run -it --rm -p 8080:8080 -v ПУТЬ_ДО_ЦІЄЇ_ПАПКИ:/usr/local/structurizr structurizr/structurizr local
```

Після запуску відкрийте http://localhost:8080.
