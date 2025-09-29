import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lista de Tarefas',
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
      home: const ListPage(),
    );
  }
}

class ListPage extends StatefulWidget {
  const ListPage({super.key});
  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final TextEditingController _listControl = TextEditingController();
  final CollectionReference _list = FirebaseFirestore.instance.collection(
    'tarefas',
  );

  @override
  void initState() {
    super.initState();
    // Se quiser rodar a migração automaticamente apenas uma vez,
    // descomente a linha abaixo, execute o app e depois comente novamente.
    // migrateMissingStatus();
  }

  Future<void> _addList() async {
    if (_listControl.text.isNotEmpty) {
      await _list.add({
        "titulo": _listControl.text,
        "status": "Pendente", // garantir que novos documentos já tenham status
        "times": Timestamp.now(),
      });
      _listControl.clear();
    }
  }

  Future<void> _deleteTask(String id) async {
    await _list.doc(id).delete();
  }

  Future<void> _updateStatus(String id, String newStatus) async {
    await _list.doc(id).update({"status": newStatus});
  }

  // Função de migração: adiciona status: "Pendente" em documentos que não têm o campo.
  Future<void> migrateMissingStatus() async {
    final QuerySnapshot snapshot = await _list.get();
    int updated = 0;
    for (final doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>? ?? {};
      if (!data.containsKey('status')) {
        await _list.doc(doc.id).update({'status': 'Pendente'});
        updated++;
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Migração finalizada. Documentos atualizados: $updated'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tarefas'),
        backgroundColor: Colors.blue.shade700,
        elevation: 4,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => migrateMissingStatus(),
        label: const Text('Migrar status'),
        icon: const Icon(Icons.upgrade),
      ),
      body: Column(
        children: [
          // Campo para adicionar tarefas
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _listControl,
                    decoration: InputDecoration(
                      labelText: 'Nova Tarefa',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _addList,
                  icon: const Icon(Icons.add),
                  label: const Text("Adicionar"),
                ),
              ],
            ),
          ),

          // Lista de tarefas
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _list.orderBy('times', descending: true).snapshots(),
              builder: (context, AsyncSnapshot<QuerySnapshot> streamSnapshot) {
                if (streamSnapshot.hasData) {
                  final docs = streamSnapshot.data!.docs;
                  if (docs.isEmpty) {
                    return const Center(
                      child: Text("Nenhuma tarefa adicionada."),
                    );
                  }

                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final docSnap = docs[index];
                      // leitura segura do mapa de dados
                      final Map<String, dynamic> data =
                          (docSnap.data() as Map<String, dynamic>?) ?? {};

                      final String titulo = (data['titulo'] ?? 'Sem título')
                          .toString();
                      final String status = (data['status'] ?? 'Pendente')
                          .toString();

                      return Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        elevation: 3,
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: ListTile(
                          leading: Icon(
                            status == "Concluída"
                                ? Icons.check_circle
                                : status == "Em andamento"
                                ? Icons.timelapse
                                : Icons.pending_actions,
                            color: status == "Concluída"
                                ? Colors.green
                                : status == "Em andamento"
                                ? Colors.orange
                                : Colors.grey,
                          ),
                          title: Text(
                            titulo,
                            style: TextStyle(
                              fontSize: 16,
                              decoration: status == "Concluída"
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Text("Status: $status"),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Botão para mudar status (menu)
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.edit),
                                onSelected: (value) =>
                                    _updateStatus(docSnap.id, value),
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: "Pendente",
                                    child: Text("Pendente"),
                                  ),
                                  PopupMenuItem(
                                    value: "Em andamento",
                                    child: Text("Em andamento"),
                                  ),
                                  PopupMenuItem(
                                    value: "Concluída",
                                    child: Text("Concluída"),
                                  ),
                                ],
                              ),
                              // Botão de deletar
                              IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                onPressed: () => _deleteTask(docSnap.id),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                }

                if (streamSnapshot.hasError) {
                  return Center(child: Text('Erro: ${streamSnapshot.error}'));
                }

                return const Center(child: CircularProgressIndicator());
              },
            ),
          ),
        ],
      ),
    );
  }
}
