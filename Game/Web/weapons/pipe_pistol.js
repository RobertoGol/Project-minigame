// weapons/pipe_pistol.js
WeaponManager.register('pipe_pistol', {
    name: 'Самопал',
    damage: 15,
    type: 'ranged',
    projectileColor: 0xffff00, // Желтая пуля
    createMesh: function() {
        const mesh = new THREE.Mesh(
            new THREE.BoxGeometry(0.1, 0.1, 0.8),
            new THREE.MeshStandardMaterial({ color: 0x888888 })
        );
        mesh.position.set(0.4, 1.0, 0.3); 
        mesh.rotation.x = Math.PI / 4;
        return mesh;
    }
});