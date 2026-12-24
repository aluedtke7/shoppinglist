import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pocketbase/pocketbase.dart';

import 'package:shoppinglist/classic/component/article_selection_card.dart';
import 'package:shoppinglist/classic/component/recipe_card.dart';
import 'package:shoppinglist/classic/view/article_edit_page.dart';
import 'package:shoppinglist/component/i18n_util.dart';
import 'package:shoppinglist/component/snackbars.dart';
import 'package:shoppinglist/model/article.dart';
import 'package:shoppinglist/model/recipe.dart';
import 'package:shoppinglist/provider/pocket_base_prov.dart';

// The other dialogs only differ by their theme, so both UI styles share them.
export 'package:shoppinglist/component/dialogs.dart' hide searchForArticle, selectRecipeDialog;

Future<Recipe?> selectRecipeDialog(BuildContext context, PocketBaseProvider pbp) async {
  return showDialog<Recipe>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        title: Text(i18n(context).p_recipes_select),
        content: SizedBox(
          width: 400,
          height: 400,
          child: ListView.builder(
            itemCount: pbp.allRecipes.length,
            itemBuilder: (c, i) {
              final r = pbp.allRecipes[i];
              final count = pbp.recipeArticleCount[r.id] ?? 0;
              return RecipeCard(
                recipe: r,
                articleCount: count,
                onTap: () => Navigator.of(c).pop(r),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(i18n(context).com_cancel),
          )
        ],
      );
    },
  );
}

Future<Article?> searchForArticle(BuildContext context, PocketBaseProvider pbp,
    {bool dontAdd = false, bool showAll = false}) async {
  Timer? delayedSearch;
  var textController = TextEditingController();
  var textField = TextField(
    decoration: InputDecoration(labelText: i18n(context).com_search_term),
    autofocus: true,
    controller: textController,
    onChanged: (text) {
      delayedSearch?.cancel();
      delayedSearch = Timer(const Duration(milliseconds: 750), () {
        if (text.length < 3) {
          pbp.clearSearchList();
        } else {
          pbp.searchForArticles(text, showAll).catchError((e) {
            if (e is ClientException && context.mounted) {
              showErrorSnackbar(context, e);
            }
          });
        }
      });
    },
  );

  return showDialog<Article?>(
      context: context,
      builder: (ctx) {
        final mq = MediaQuery.of(ctx);
        final isMobile = mq.size.width < 600;
        return Scaffold(
          backgroundColor: const Color.fromARGB(0, 0, 0, 0),
          body: AlertDialog(
            insetPadding:
                isMobile ? const EdgeInsets.all(8) : const EdgeInsets.symmetric(horizontal: 40.0, vertical: 24.0),
            titlePadding: const EdgeInsets.only(left: 12, right: 12, top: 12),
            contentPadding: const EdgeInsets.only(left: 12, right: 12),
            actionsPadding: const EdgeInsets.only(left: 12, right: 12, bottom: 8),
            title: Text(i18n(context).p_active_tooltip),
            backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
            actionsAlignment: MainAxisAlignment.spaceBetween,
            content: SizedBox(
              width: isMobile ? double.maxFinite : mq.size.width * 0.7,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  textField,
                  Expanded(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemBuilder: (context, idx) {
                        return ArticleSelectionCard(
                          article: pbp.searchArticles[idx],
                        );
                      },
                      itemCount: pbp.searchArticles.length,
                    ),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              ElevatedButton(
                autofocus: false,
                onPressed: () {
                  Navigator.of(ctx).pop(null);
                },
                child: Text(i18n(context).com_back),
              ),
              Text(i18n(context).com_num_articles(pbp.searchArticles.length)),
              if (!dontAdd)
                ElevatedButton.icon(
                    onPressed: textController.text.isNotEmpty
                        ? () {
                            Navigator.pushReplacementNamed(context, ArticleEditPage.routeName,
                                arguments: Article(
                                  active: !dontAdd,
                                  amount: 1,
                                  article: textController.text,
                                ));
                          }
                        : null,
                    icon: const Icon(Icons.add_sharp),
                    label: Text(i18n(context).com_new)),
            ],
          ),
        );
      });
}
