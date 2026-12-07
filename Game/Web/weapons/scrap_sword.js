// weapons/scrap_sword.js
WeaponManager.register('scrap_sword', {
    name: 'Меч из обломков',
    damage: 25,
    type: 'melee',
    createMesh: function() {
        const mesh = new THREE.Mesh(
            new THREE.BoxGeometry(0.05, 0.05, 1.2),
            new THREE.MeshStandardMaterial({ color: 0xaaaaaa })
        );
        mesh.position.set(0.4, 1.0, 0.5); 
        mesh.rotation.x = Math.PI / 6;
        return mesh;
    }
});