package dev.eron.demo

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import dev.eron.demo.data.Product
import dev.eron.demo.ui.CartScreen
import dev.eron.demo.ui.CatalogueScreen
import dev.eron.demo.ui.ChaosScreen

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                val cart = remember { mutableStateListOf<Product>() }
                var tab by remember { mutableStateOf("Catalogue") }
                Scaffold(bottomBar = {
                    NavigationBar {
                        listOf("Catalogue", "Cart", "Chaos").forEach {
                            NavigationBarItem(selected = tab == it, onClick = { tab = it }, icon = {}, label = { Text(it) })
                        }
                    }
                }) { padding ->
                    val modifier = Modifier.padding(padding)
                    when (tab) {
                        "Catalogue" -> CatalogueScreen(cart, modifier)
                        "Cart" -> CartScreen(cart, modifier)
                        else -> ChaosScreen(modifier)
                    }
                }
            }
        }
    }
}
