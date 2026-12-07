// weapons/magic_staff.js
WeaponManager.register('magic_staff', {
    name: 'Посох Искры',
    damage: 30,
    type: 'magic',
    projectileColor: 0x8a2be2, // Фиолетовый шар
    createMesh: function() {
        const group = new THREE.Group();
        const staff = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 1.5), new THREE.MeshStandardMaterial({ color: 0x5d4037 }));
        const orb = new THREE.Mesh(new THREE.SphereGeometry(0.15), new THREE.MeshStandardMaterial({ color: 0x8a2be2, emissive: 0x4b0082 }));
        orb.position.y = 0.8;
        group.add(staff, orb);
        group.position.set(0.4, 1.0, 0.3);
        return group;
    }
});