// engine.js - Настройка графического движка
const Engine = {
    scene: null,
    camera: null,
    renderer: null,

    init: function() {
        this.scene = new THREE.Scene();
        this.scene.background = new THREE.Color(0x2b2623);
        this.scene.fog = new THREE.FogExp2(0x2b2623, 0.015);

        const aspect = window.innerWidth / window.innerHeight;
        this.camera = new THREE.OrthographicCamera(
            -CONFIG.camZoom * aspect, CONFIG.camZoom * aspect, 
            CONFIG.camZoom, -CONFIG.camZoom, 0.1, 1000
        );

        this.renderer = new THREE.WebGLRenderer({ antialias: false });
        this.renderer.setSize(window.innerWidth, window.innerHeight);
        this.renderer.shadowMap.enabled = true;
        document.body.appendChild(this.renderer.domElement);

        // Обработка ресайза окна
        window.addEventListener('resize', () => {
            const newAspect = window.innerWidth / window.innerHeight;
            this.camera.left = -CONFIG.camZoom * newAspect; 
            this.camera.right = CONFIG.camZoom * newAspect;
            this.camera.top = CONFIG.camZoom; 
            this.camera.bottom = -CONFIG.camZoom;
            this.camera.updateProjectionMatrix();
            this.renderer.setSize(window.innerWidth, window.innerHeight);
        });

        return { scene: this.scene, camera: this.camera, renderer: this.renderer };
    }
};