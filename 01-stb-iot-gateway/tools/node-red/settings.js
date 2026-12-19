/**
 * Node-RED Settings untuk STB HG680P IoT Gateway
 * Dioptimalkan untuk RAM terbatas (2GB) & ketahanan saat listrik mati.
 */
module.exports = {
    flowFile: 'flows.json',
    flowFilePretty: true,

    uiPort: process.env.PORT || 1880,

    mqttReconnectTime: 5000,
    serialReconnectTime: 5000,
    debugMaxLength: 1000,

    // Simpan context (counter pulse / state terakhir) ke disk agar tahan reboot/mati listrik
    contextStorage: {
        default: {
            module: "localfilesystem",
            config: {
                flushInterval: 30
            }
        }
    },

    exportGlobalContextKeys: false,

    logging: {
        console: {
            level: "info",
            metrics: false,
            audit: false
        }
    },

    editorTheme: {
        projects: {
            enabled: false
        }
    }
};
