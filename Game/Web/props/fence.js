// props/fence.js
DecorManager.register('fence', function(options) {
    const length = options.length || 5; // Длина забора в сегментах
    const group = new THREE.Group();
    const fenceMat = MaterialManager.createToonMaterial(0x8d6e63);

    for (let i = 0; i < length; i++) {
        // Столбик
        const post = new THREE.Mesh(new THREE.BoxGeometry(0.15, 1.2, 0.15), fenceMat);
        post.position.set(i * 1.5, 0.6, 0);
        post.castShadow = true;
        
        // Перекладина (между столбиками)
        if (i < length - 1) {
            const rail = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.1, 0.1), fenceMat);
            rail.position.set(i * 1.5 + 0.75, 0.8, 0);
            rail.castShadow = true;
            group.add(rail);
        }
        group.add(post);
    }
    return group;
});