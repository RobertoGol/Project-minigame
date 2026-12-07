// locations/camp.js
LocationManager.register('camp', function(group) {
    // 1. Освещение
    const ambientLight = new THREE.AmbientLight(0xffffff, 0.6);
    const dirLight = new THREE.DirectionalLight(0xffeedd, 1.2);
    dirLight.position.set(15, 25, 10);
    dirLight.castShadow = true;
    dirLight.shadow.mapSize.set(1024, 1024);
    group.add(ambientLight, dirLight);

    // 2. Земля (трава)
    const grassTex = TextureGenerator.createGrassTexture();
    const groundMat = MaterialManager.createToonMaterial(0xffffff, grassTex);
    const ground = new THREE.Mesh(new THREE.PlaneGeometry(60, 60), groundMat);
    ground.rotation.x = -Math.PI / 2;
    ground.receiveShadow = true;
    group.add(ground);

    // 3. Окружение базы
    function createBox(w, h, d, color, x, y, z) {
        const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), MaterialManager.createToonMaterial(color));
        mesh.position.set(x, y + h / 2, z);
        mesh.castShadow = true; mesh.receiveShadow = true;
        group.add(mesh); return mesh;
    }

    createBox(8, 0.2, 8, 0x3d3d3d, -6, 0, -6); 
    createBox(8, 4, 0.4, 0x6e473b, -6, 0, -10); 
    const workbench = createBox(2.2, 1, 1, 0xb86f35, -7, 0.2, -8.5); 
    const scrapNode = createBox(1, 1, 1, 0x888888, 2, 0, -2);
    const terminal = createBox(1, 1.5, 1, 0x22aaff, 5, 0, -5);
    terminal.userData.isTerminal = true;

    // 4. ДЕКОР ЧЕРЕЗ МЕНЕДЖЕР
    DecorManager.spawn(group, 'fence', -10, 2, { length: 6 });
    DecorManager.spawn(group, 'tree', 10, -10, { scale: 1.2 });
    DecorManager.spawn(group, 'tree', 12, -8, { scale: 0.9 });
    DecorManager.spawn(group, 'tree', -15, 5, { scale: 1.5 });
    DecorManager.spawn(group, 'rock', 8, 2, { scale: 1.2 });
    DecorManager.spawn(group, 'rock', -5, 8, { scale: 0.8 });

    // 5. Данные локации
    group.userData = {
        name: 'Лагерь C.A.M.P.',
        spawnPoint: new THREE.Vector3(0, 0, 0),
        workbench: workbench,
        scrapNode: scrapNode,
        lootPoints: []
    };
});