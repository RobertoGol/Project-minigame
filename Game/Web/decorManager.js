// decorManager.js - Менеджер декораций
const DecorManager = {
    registry: {},
    activeProps: [],

    // Регистрация нового типа декорации
    register: function(id, constructorFunction) {
        this.registry[id] = constructorFunction;
    },

    // Спавн декорации в конкретной локации
    spawn: function(parentGroup, type, x, z, options = {}) {
        if (!this.registry[type]) {
            console.warn(`Декорация типа "${type}" не найдена!`);
            return null;
        }

        // Вызываем функцию-конструктор из файла декорации
        const propMesh = this.registry[type](options);
        
        // Позиционируем
        propMesh.position.set(x, 0, z);
        
        // Добавляем в группу локации
        parentGroup.add(propMesh);
        this.activeProps.push(propMesh);
        
        return propMesh;
    },

    // Очистка (вызывается при смене локации)
    clear: function() {
        this.activeProps = [];
    }
};