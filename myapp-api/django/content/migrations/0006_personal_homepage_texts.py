"""2026-12-06: MuyBien を仕事を受け付けない個人のホームページにしたので、仕事向けの見出しを書き換える。

Lab の「サイトの内容」で書き換え済みの値は上書きしない（最初に入れた文言のままのものだけを変える）。
"""
from django.db import migrations

# key: (以前の文言, 新しい文言)
CHANGES = {
    'home_hero_title_line1': ('Build Faster.', "Hi, I'm Kenji."),
    'home_hero_title_line2': ('Ship Smarter.', 'I build things.'),
    'home_hero_subtitle': (
        'AI × Django × AWS で、あなたのプロダクトを最速で動かすエンジニア。',
        'AI × Django × AWS で、ものづくりを楽しむエンジニア。\nつくったものや日々のことを載せています。',
    ),
    'home_stack_heading': ('使いこなす技術', 'よく使う技術'),
    'portfolio_heading': ('実績・ポートフォリオ', 'つくったもの'),
}


def forward(apps, schema_editor):
    SiteText = apps.get_model('content', 'SiteText')
    for key, (old, new) in CHANGES.items():
        SiteText.objects.filter(key=key, value=old).update(value=new)


def backward(apps, schema_editor):
    SiteText = apps.get_model('content', 'SiteText')
    for key, (old, new) in CHANGES.items():
        SiteText.objects.filter(key=key, value=new).update(value=old)


class Migration(migrations.Migration):

    dependencies = [
        ('content', '0005_alter_contentitem_section'),
    ]

    operations = [
        migrations.RunPython(forward, backward),
    ]
