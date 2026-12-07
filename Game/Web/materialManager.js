// materialManager.js - Управление материалами (Аниме-стиль)
const MaterialManager = {
    // Создаем градиент для Toon-материала (ступенчатая тень)
    gradientMap: null,

    init: function() {
        // Создаем DataTexture (3 пикселя: светлый, средний, темный)
        const colors = new Uint8Array([
            100, 100, 100, 255, // Тень
            180, 180, 180, 255, // Полутень
            255, 255, 255, 255  // Свет
        ]);
        this.gradientMap = new THREE.DataTexture(colors, 3, 1, THREE.RGBAFormat);
        this.gradientMap.needsUpdate = true;
        this.gradientMap.minFilter = THREE.NearestFilter;
        this.gradientMap.magFilter = THREE.NearestFilter;
    },

    // Создать Toon-материал
    createToonMaterial: function(color, map = null) {
        return new THREE.MeshToonMaterial({
            color: color,
            gradientMap: this.gradientMap,
            map: map
        });
    }
};

// УДАЛИТЕ СТРОКУ: MaterialManager.init();