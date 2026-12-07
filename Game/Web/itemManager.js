// itemManager.js
const ItemManager = {
    registry: {},
    inventory: {}, // Здесь хранятся предметы игрока

    register: function(id, data) {
        this.registry[id] = data;
    },

    init: function() {
        // Привязываем клавишу I
        window.addEventListener('keydown', (e) => {
            if (e.code === 'KeyI') this.toggleInventory();
        });
    },

    add: function(id, amount) {
        if (!this.inventory[id]) this.inventory[id] = 0;
        this.inventory[id] += amount;
        
        // Синхронизируем со старым GAME_STATE.scrap для совместимости
        if (id === 'scrap') GAME_STATE.scrap = this.inventory[id];
        
        UI.updateStats();
    },

    remove: function(id, amount) {
        if (this.inventory[id] >= amount) {
            this.inventory[id] -= amount;
            if (id === 'scrap') GAME_STATE.scrap = this.inventory[id];
            UI.updateStats();
            return true;
        }
        return false;
    },

    get: function(id) {
        return this.inventory[id] || 0;
    },

    toggleInventory: function() {
        const invMenu = document.getElementById('inventory-menu');
        if (invMenu.style.display === 'block') {
            invMenu.style.display = 'none';
        } else {
            this.renderInventory();
            invMenu.style.display = 'block';
        }
    },

    renderInventory: function() {
        const list = document.getElementById('inventory-list');
        list.innerHTML = '';
        
        for (const [id, count] of Object.entries(this.inventory)) {
            if (count > 0 && this.registry[id]) {
                const item = this.registry[id];
                const div = document.createElement('div');
                div.className = 'inv-item';
                div.innerHTML = `<span>${item.name}</span> <span>x${count}</span>`;
                list.appendChild(div);
            }
        }
    }
};