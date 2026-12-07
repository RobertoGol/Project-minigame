loadThreeAndStart(initGame);

function initGame() {
    MaterialManager.init(); 
    ItemManager.init();
    WeaponManager.init();
    
    // 1. Запуск движка
    const { scene, camera, renderer } = Engine.init();
    
    // 2. Создание мира и игрока
    const world = createWorld(scene);
    const player = createPlayer(scene); // <--- Игрок создается здесь
    
    window.sceneRef = scene;
    window.playerRef = player;
    window.worldRef = world;
    
    // Если класс не выбран, ставим Стража по умолчанию для статов
    player.classData = CLASSES[GAME_STATE.playerClass] || CLASSES['guardian'];

    // 3. Инициализация модулей
    GameActions.init(player, world);
    Controls.init({
        player: player,
        interact: GameActions.interact,
        useSkill: GameActions.useSkill,
        camera: camera,
        renderer: renderer
    });

    document.getElementById('skill-1').addEventListener('click', () => GameActions.useSkill(1));
    document.getElementById('skill-2').addEventListener('click', () => GameActions.useSkill(2));
    document.getElementById('skill-3').addEventListener('click', () => GameActions.useSkill(3));
    document.getElementById('skill-4').addEventListener('click', () => GameActions.useSkill(4));

    window.closeMenus = () => document.getElementById('workbench-menu').style.display = 'none';

    // 4. Игровой цикл
    const clock = new THREE.Clock();
    function animate() {
        requestAnimationFrame(animate);
        let dt = clock.getDelta();
        
        // Ждем выбора класса
        if (!GAME_STATE.playerClass) {
            renderer.render(scene, camera);
            return;
        }

        // Замедление V.A.T.S.
        if (VatsManager.isActive) {
            dt *= 0.1; 
        }

        // --- ОБНОВЛЕНИЕ ЛОГИКИ ---
        GAME_STATE.mp = Math.min(GAME_STATE.maxMp, GAME_STATE.mp + 3 * dt);
        player.update(dt, Controls.keys, world); // Движение игрока
        EnemyAI.update(dt, player, GAME_STATE);  // ИИ
        ProjectileManager.update(dt, world.enemy); // Пули
        SurvivalManager.update(dt); // Голод/Радиация (если есть)

        // --- ОБНОВЛЕНИЕ UI ---
        const interactionState = GameActions.getInteractionState(player, world);
        UI.updateStats();
        UI.updateInteractButton(interactionState, GAME_STATE.carParts);
        UI.updateCamera(player, camera);
        UI.updateEnemyHpBar(world.enemy, camera);

        // Рендер кадра
        renderer.render(scene, camera);
    }
    
    animate();
}