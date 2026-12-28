package com.kentron.kentron_app

import androidx.core.content.FileProvider

/**
 * Empresta a outro programa um arquivo que o app criou. Classe própria para não
 * colidir com o provedor de outro plugin.
 */
class ArquivosDoAppProvider : FileProvider()
