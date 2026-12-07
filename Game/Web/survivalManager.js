// survivalManager.js - Система выживания (Fallout 76 Style)
const SurvivalManager = {
    // Таймеры (чтобы не уменьшать голод каждый кадр, а раз в N секунд)
    tickRate: 5, 
    timeAccumulator: 0,

    update: function(dt) {
        // Если игра на паузе (выбор класса), не тратим ресурсы
        if (!GAME_STATE.playerClass) return;

        this.timeAccumulator += dt;

        // Каждые 5 секунд реального времени
        if (this.timeAccumulator >= this.tickRate) {
            this.timeAccumulator = 0;
            this.processSurvivalTick();
        }

        // Постоянное влияние радиации (уменьшает макс. HP)
        this.applyRadiationEffects();
    },

    processSurvivalTick: function() {
        // Уменьшаем голод и жажду (примерно 0.5 единицы за тик)
        GAME_STATE.hunger = Math.max(0, GAME_STATE.hunger - 0.5);
        GAME_STATE.thirst = Math.max(0, GAME_STATE.thirst - 0.8); // Пить хочется быстрее

        // Если голоден или обезвожен - теряем HP
        if (GAME_STATE.hunger <= 0 || GAME_STATE.thirst <= 0) {
            GAME_STATE.hp = Math.max(0, GAME_STATE.hp - 2);
            UI.updateStats();
            
            // Если HP упало до 0 из-за голода
            if (GAME_STATE.hp <= 0) {
                alert('ВЫ УМЕРЛИ ОТ ГОЛОДА/ЖАЖДЫ!');
                GAME_STATE.hp = 50;
                GAME_STATE.hunger = 50;
                GAME_STATE.thirst = 50;
                if (window.playerRef) window.playerRef.group.position.set(0, 0, 0);
            }
        }
    },

    applyRadiationEffects: function() {
        // Радиация уменьшает максимальное HP
        // Например, при 50 рад, макс HP падает на 50% (до 75 из 150)
        const radPenalty = (GAME_STATE.rads / GAME_STATE.maxRads) * GAME_STATE.baseMaxHp;
        const effectiveMaxHp = Math.max(10, GAME_STATE.baseMaxHp - radPenalty);
        
        // Если текущее HP больше эффективного максимума - срезаем
        if (GAME_STATE.hp > effectiveMaxHp) {
            GAME_STATE.hp = effectiveMaxHp;
            UI.updateStats();
        }
    },

    // Добавить радиацию (например, от грязной воды или врагов)
    addRads: function(amount) {
        GAME_STATE.rads = Math.min(GAME_STATE.maxRads, GAME_STATE.rads + amount);
        UI.updateStats();
    },

    // Вылечить радиацию (RadAway)
    removeRads: function(amount) {
        GAME_STATE.rads = Math.max(0, GAME_STATE.rads - amount);
        UI.updateStats();
    },

    // Поесть / Попить
    consume: function(type, amount) {
        if (type === 'food') GAME_STATE.hunger = Math.min(100, GAME_STATE.hunger + amount);
        if (type === 'water') GAME_STATE.thirst = Math.min(100, GAME_STATE.thirst + amount);
        UI.updateStats();
    }
};