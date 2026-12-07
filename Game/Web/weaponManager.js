// weaponManager.js
const WeaponManager = {
    registry: {},

    register: function(id, data) {
        this.registry[id] = data;
    },

    init: function() {
        // Горячие клавиши для смены оружия
        window.addEventListener('keydown', (e) => {
            if (e.code === 'Digit5') this.equip('pipe_pistol');
            if (e.code === 'Digit6') this.equip('scrap_sword');
            if (e.code === 'Digit7') this.equip('magic_staff');
        });
    },

    equip: function(id) {
        const weapon = this.registry[id];
        if (!weapon) return;

        if (!window.playerRef || !window.playerRef.group) return;

        // Удаляем старое оружие
        const oldWeapon = window.playerRef.group.getObjectByName('held_weapon');
        if (oldWeapon) window.playerRef.group.remove(oldWeapon);

        // Создаем новую модель через функцию из файла оружия
        const mesh = weapon.createMesh();
        mesh.name = 'held_weapon';
        window.playerRef.group.add(mesh);

        GAME_STATE.equippedWeapon = id;
        console.log(`Экипировано: ${weapon.name}`);
    }
};