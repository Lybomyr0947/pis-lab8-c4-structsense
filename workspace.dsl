workspace "StructSense" "Інформаційна система моніторингу стану конструкцій мостів та будівель за вібраційними та тензометричними датчиками" {

    !identifiers hierarchical
    !impliedRelationships false

    model {
        admin = person "Адміністратор" "Налаштовує споруди, зони, датчики й пороги (UC-02, UC-03)"
        manager = person "Керівник об'єкта" "Формує звіти про стан конструкцій (UC-10)"
        tech = person "Технік обслуговування" "Виконує й фіксує інженерні заходи на закріпленій споруді (UC-09)"
        eng = person "Інженер-мостовик" "Аналізує відхилення, ухвалює рішення, призначає заходи й закриває відхилення (UC-06...UC-08)"

        gateway = softwareSystem "Мережа датчиків і шлюз збору даних (ES-03)" "IoT-шлюзи об'єктів, що передають вимірювання вібраційних і тензометричних датчиків" "External"
        meteo = softwareSystem "Сервіс метеоданих (ES-01)" "Надає температуру, вітер і опади для зони й часу події" "External"
        notify = softwareSystem "Сервіс сповіщень SMS/Email (ES-02)" "Доставляє SMS та Email відповідальним особам" "External"

        ss = softwareSystem "StructSense" "Збирає вимірювання, виявляє відхилення стану конструкцій, сповіщає інженерів і супроводжує реагування" {
            web = container "Веб-застосунок" "Інтерфейс для всіх ролей: відхилення, заходи, конфігурація, звіти; українська мова, метричні одиниці" "TypeScript, React (SPA)" "Browser"
            api = container "StructSense API" "Модульний моноліт: автентифікація й ролі, конфігурація, відхилення, заходи, звіти (UC-01...UC-03, UC-06...UC-10)" "Python 3.12, FastAPI"
            broker = container "MQTT-брокер" "Приймає пакети вимірювань від шлюзів, зберігає їх у постійних сесіях до підтвердження (QoS 1)" "Eclipse Mosquitto 2" "Queue"
            mon = container "Сервіс моніторингу" "Фоновий процес UC-04: фільтрує вимірювання, розраховує показники, порівнює з порогами, реєструє відхилення" "Python 3.12, paho-mqtt, FastAPI" {
                group "Вхідні адаптери" {
                    mqttSub = component "Підписник MQTT" "Підписується на теми вимірювань і передає пакети на обробку" "Python, paho-mqtt"
                    httpRecv = component "HTTP-приймач вимірювань" "Приймає пакети від шлюзів, що працюють за HTTP" "FastAPI router"
                }
                group "Ядро застосунку" {
                    detect = component "Керування виявленням" "Координує сценарій UC-04 і залежить лише від портів (інтерфейсів)" "Python-модуль"
                    domain = component "Доменна модель моніторингу" "Зона, Поріг, Відхилення, Вимірювання, Метеоконтекст: правила перевищення й оцінки рівня" "Python-модуль"
                }
                group "Вихідні адаптери (інфраструктура)" {
                    repos = component "Репозиторії MySQL" "Реалізації ІРепозиторійЗон, ІРепозиторійВідхилень, ІРепозиторійКористувачів" "SQLAlchemy 2"
                    audit = component "Журнал аудиту MySQL" "Реалізація ІЖурналАудиту: записи дій і подій в audit_log" "SQLAlchemy 2"
                    meteoAd = component "Адаптер метеосервісу" "Реалізація ІМетеосервіс: запит до ES-01, перетворення у Метеоконтекст" "Python, httpx"
                    pub = component "Публікатор сповіщень" "Реалізація ІСповіщення: публікує подію «відхилення зареєстровано» в чергу" "Python, redis-py"
                }
            }
            queue = container "Черга сповіщень" "Події відхилень, що очікують доставки" "Redis 7 Streams (AOF)" "Queue"
            worker = container "Обробник сповіщень" "Читає події, надсилає SMS і Email з повторними спробами, фіксує збій доставки" "Python 3.12 (фоновий процес)"
            db = container "База даних StructSense" "12 таблиць ЛР № 4: облікові записи, реєстр споруд і датчиків, вимірювання, відхилення, заходи, журнал аудиту" "MySQL 8.0" "Database"
        }

        // --- рівень 1: контекст
        admin -> ss "Налаштовує споруди, зони, датчики й пороги"
        manager -> ss "Формує звіти про стан конструкцій"
        tech -> ss "Отримує завдання й фіксує виконані заходи"
        eng -> ss "Аналізує відхилення та ухвалює рішення"
        gateway -> ss "Передає пакети вимірювань"
        ss -> meteo "Запитує метеоконтекст"
        ss -> notify "Надсилає сповіщення про відхилення"
        notify -> eng "Доставляє SMS та Email"

        // --- рівень 2: контейнери
        admin -> ss.web "Налаштовує конфігурацію" "HTTPS"
        manager -> ss.web "Формує звіти" "HTTPS"
        tech -> ss.web "Фіксує заходи" "HTTPS"
        eng -> ss.web "Опрацьовує відхилення" "HTTPS"
        ss.web -> ss.api "Викликає API з токеном доступу" "JSON/HTTPS"
        ss.api -> ss.db "Читає й записує дані" "SQL/TCP"
        gateway -> ss.broker "Публікує пакети вимірювань" "MQTT/TLS"
        gateway -> ss.mon "Надсилає пакети вимірювань (HTTP-шлюзи)" "JSON/HTTPS"
        ss.mon -> ss.broker "Отримує пакети за підпискою" "MQTT"
        ss.mon -> ss.db "Читає зони й пороги, записує відхилення й аудит" "SQL/TCP"
        ss.mon -> meteo "Запитує метеоконтекст" "JSON/HTTPS"
        ss.mon -> ss.queue "Публікує подію «відхилення зареєстровано»" "Redis (XADD)"
        ss.worker -> ss.queue "Читає події сповіщень" "Redis (XREADGROUP)"
        ss.worker -> ss.db "Читає контакти, фіксує збій доставки" "SQL/TCP"
        ss.worker -> notify "Надсилає SMS та Email" "JSON/HTTPS"

        // --- рівень 3: компоненти сервісу моніторингу
        ss.mon.mqttSub -> ss.broker "Підписується на теми вимірювань" "MQTT"
        gateway -> ss.mon.httpRecv "Надсилає пакети вимірювань" "JSON/HTTPS"
        ss.mon.mqttSub -> ss.mon.detect "Передає пакет: обробитиПакет()" "виклик у процесі"
        ss.mon.httpRecv -> ss.mon.detect "Передає пакет: обробитиПакет()" "виклик у процесі"
        ss.mon.detect -> ss.mon.domain "Перевіряє пороги, оцінює рівень, створює відхилення" "виклик у процесі"
        ss.mon.detect -> ss.mon.repos "Завантажує зони, шукає відкрите відхилення, зберігає відхилення" "порт ІРепозиторій…"
        ss.mon.detect -> ss.mon.audit "Записує дії й події" "порт ІЖурналАудиту"
        ss.mon.detect -> ss.mon.meteoAd "Запитує метеоконтекст" "порт ІМетеосервіс"
        ss.mon.detect -> ss.mon.pub "Передає подію сповіщення" "порт ІСповіщення"
        ss.mon.repos -> ss.db "Читає й записує дані" "SQL/TCP"
        ss.mon.audit -> ss.db "Записує в audit_log" "SQL/TCP"
        ss.mon.meteoAd -> meteo "Запитує метеодані" "JSON/HTTPS"
        ss.mon.pub -> ss.queue "Публікує подію" "Redis (XADD)"

        // --- розгортання
        prod = deploymentEnvironment "Production" {
            deploymentNode "Пристрій користувача" "ПК або смартфон" "Windows, Android, iOS" {
                deploymentNode "Веб-браузер" "" "Chrome, Firefox, Safari" {
                    webInst = containerInstance ss.web
                }
            }
            deploymentNode "Хмарний провайдер" "Регіон ЄС" "IaaS" {
                deploymentNode "Сервер застосунків" "" "Ubuntu Server 24.04 LTS, Docker Engine, Docker Compose" {
                    proxy = infrastructureNode "Зворотний проксі" "Завершує TLS, роздає статичні файли веб-застосунку, балансує запити до API" "Nginx 1.26"
                    deploymentNode "api" "" "Docker-контейнер" "" 2 {
                        apiInst = containerInstance ss.api
                    }
                    deploymentNode "monitoring" "" "Docker-контейнер" {
                        monInst = containerInstance ss.mon
                    }
                    deploymentNode "mosquitto" "" "Docker-контейнер" {
                        brokerInst = containerInstance ss.broker
                    }
                    deploymentNode "redis" "" "Docker-контейнер" {
                        queueInst = containerInstance ss.queue
                    }
                    deploymentNode "notifier" "" "Docker-контейнер" {
                        workerInst = containerInstance ss.worker
                    }
                }
                deploymentNode "Сервер бази даних" "" "Ubuntu Server 24.04 LTS" {
                    deploymentNode "СКБД" "" "MySQL 8.0 Community Server" {
                        dbInst = containerInstance ss.db
                    }
                }
            }
            webInst -> proxy "Завантажує застосунок і викликає API" "HTTPS"
            proxy -> apiInst "Передає запити до API" "HTTP"
        }
    }

    views {
        systemContext ss "Context" "Діаграма системного контексту StructSense" {
            include *
            autoLayout tb
        }

        container ss "Containers" "Діаграма контейнерів StructSense" {
            include *
            autoLayout tb
        }

        component ss.mon "Components" "Діаграма компонентів контейнера «Сервіс моніторингу»" {
            include *
            autoLayout tb
        }

        dynamic ss "UC04" "Динамічна діаграма UC-04 «Виявити відхилення стану конструкції»" {
            gateway -> ss.broker "Публікує пакет вимірювань"
            ss.mon -> ss.broker "Отримує пакет за підпискою"
            ss.mon -> ss.db "Читає прив'язки, зони й пороги"
            ss.mon -> meteo "Запитує метеоконтекст для зони й часу"
            ss.mon -> ss.db "Перевіряє відкрите відхилення, реєструє відхилення й запис аудиту"
            ss.mon -> ss.queue "Публікує подію «відхилення зареєстровано» з отримувачами"
            ss.worker -> ss.queue "Отримує подію"
            ss.worker -> ss.db "Читає контакти інженерів"
            ss.worker -> notify "Надсилає SMS та Email, повторює за невдачі"
            notify -> eng "Доставляє сповіщення"
            autoLayout lr
        }

        deployment ss prod "Deployment" "Діаграма розгортання, середовище Production" {
            include *
            autoLayout tb
        }

        styles {
            element "Person" {
                shape Person
                background #08427b
                color #ffffff
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
            element "External" {
                background #8b8b8b
                color #ffffff
            }
            element "Container" {
                background #438dd5
                color #ffffff
            }
            element "Component" {
                background #85bbf0
                color #000000
            }
            element "Browser" {
                shape WebBrowser
            }
            element "Database" {
                shape Cylinder
            }
            element "Queue" {
                shape Pipe
            }
            element "Infrastructure Node" {
                background #ffffff
                color #000000
            }
            relationship "Relationship" {
                dashed true
            }
        }
    }
}
