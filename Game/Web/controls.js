// controls.js - Модуль управления
const Controls = {
    keys: {}, // Объект для хранения зажатых клавиш (для плавного движения)

    init: function(config) {
        // 1. НАЖАТИЕ КЛАВИШ (Действия)
        window.addEventListener('keydown', (e) => {
            this.keys[e.code] = true;

            // Прыжок
            if (e.code === 'Space') { 
                e.preventDefault(); 
                config.player.jump(); 
            }
            
            // Присед / Скрытность
            if (e.code === 'ControlLeft' || e.code === 'KeyC') { 
                e.preventDefault(); 
                config.player.toggleCrouch(); 
            }
            
            // Режим V.A.T.S.
            if (e.code === 'Tab') { 
                e.preventDefault(); 
                VatsManager.toggle(); // <--- Вызов нового менеджера
            }
            
            // Взаимодействие (Верстак, Машина, Лут)
            if (e.code === 'KeyF') {
                config.interact();
            }
            
            // Скиллы (1-4)
            if (e.code === 'Digit1') config.useSkill(1);
            if (e.code === 'Digit2') config.useSkill(2);
            if (e.code === 'Digit3') config.useSkill(3);
            if (e.code === 'Digit4') config.useSkill(4);
        });

        // 2. ОТПУСКАНИЕ КЛАВИШ
        window.addEventListener('keyup', (e) => {
            this.keys[e.code] = false;
        });

        // 3. ИЗМЕНЕНИЕ РАЗМЕРА ОКНА
        window.addEventListener('resize', () => {
            const newAspect = window.innerWidth / window.innerHeight;
            config.camera.left = -CONFIG.camZoom * newAspect; 
            config.camera.right = CONFIG.camZoom * newAspect;
            config.camera.top = CONFIG.camZoom; 
            config.camera.bottom = -CONFIG.camZoom;
            config.camera.updateProjectionMatrix();
            config.renderer.setSize(window.innerWidth, window.innerHeight);
        });

        // 4. ЗАЩИТА ОТ КОНТЕКСТНОГО МЕНЮ (ПКМ)
        window.addEventListener('contextmenu', (e) => {
            e.preventDefault();
        });
    }
};