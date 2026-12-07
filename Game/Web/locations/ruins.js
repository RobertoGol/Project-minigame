// locations/ruins.js
LocationManager.register('ruins', function(group) {
    // 1. Мрачное освещение
    const ambientLight = new THREE.AmbientLight(0x552222, 0.8);
    const dirLight = new THREE.DirectionalLight(0xff4422, 0.6);
    dirLight.position.set(10, 20, 5);
    group.add(ambientLight, dirLight);

    // 2. Земля (выжженная)
    const groundMat = MaterialManager.createToonMaterial(0x331111);
    const ground = new THREE.Mesh(new THREE.PlaneGeometry(60, 60), groundMat);
    ground.rotation.x = -Math.PI / 2;
    group.add(ground);

    // 3. Обломки зданий (баррикады)
    function createRubble(w, h, d, x, z) {
        const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), MaterialManager.createToonMaterial(0x444444));
        mesh.position.set(x, h / 2, z);
        mesh.rotation.y = Math.random() * Math.PI;
        mesh.castShadow = true;
        group.add(mesh);
    }
    createRubble(6, 2, 0.5, -5, -5);
    createRubble(0.5, 3, 4, 8, 2);
    createRubble(3, 1, 3, 0, -10);

    // 4. ДЕКОР ЧЕРЕЗ МЕНЕДЖЕР
    // Мертвые деревья и большие камни
    DecorManager.spawn(group, 'tree', 15, 15, { scale: 1.5, dead: true });
    DecorManager.spawn(group, 'tree', -12, 12, { scale: 1.2, dead: true });
    DecorManager.spawn(group, 'rock', -12, 12, { scale: 2.0 });
    DecorManager.spawn(group, 'rock', 10, -15, { scale: 1.5 });

    // 5. Данные локации
    group.userData = {
        name: 'Руины',
        spawnPoint: new THREE.Vector3(0, 0, 5),
        workbench: null,
        scrapNode: null,
        lootPoints: [
            { id: 'scrap', x: -5, z: -5 },
            { id: 'pipe_pistol', x: 8, z: 2 },
            { id: 'stimpak', x: 0, z: -10 }
        ]
    };
});