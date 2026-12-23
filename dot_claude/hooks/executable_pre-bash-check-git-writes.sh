#!/usr/bin/env bash
# Refuse sandboxed Git writes that can stop halfway on read-only paths. Remove once
# piped (anthropics/claude-code#103677), cd-prefixed and `git -C` writes all succeed unprompted.

IFS= read -r -d '' input || true
[[ $input == *git* ]] || exit 0

perl -MJSON::PP -e '
  use strict; use warnings;
  my $in = decode_json(do { local $/; <STDIN> });
  exit 0 if $in->{tool_input}{dangerouslyDisableSandbox};
  my $cmd = $in->{tool_input}{command} // "";

  my @segs = ({w => [], op => "", complex => 0});
  my ($word, $inw, @heredocs) = ("", 0);
  my $flush = sub {
    return unless $inw;
    push @{$segs[-1]{w}}, $word unless delete $segs[-1]{redir};
    ($word, $inw) = ("", 0);
  };
  my $split = sub { $flush->(); $segs[-1]{op} = shift; push @segs, {w => [], op => "", complex => 0} };

  pos($cmd) = 0;
  while (pos($cmd) < length $cmd) {
    if ($cmd =~ /\G\x27([^\x27]*)\x27?/gc) { $word .= $1; $inw = 1 }
    elsif ($cmd =~ /\G"((?:\\.|[^"\\])*)"?/gcs) {
      my $s = $1;
      $segs[-1]{complex} = 1 if $s =~ /(?:^|[^\\])(?:\\\\)*(?:`|\$\()/;
      $s =~ s/\\(.)/$1/gs;
      $word .= $s; $inw = 1;
    } elsif ($cmd =~ /\G\\(.)/gcs) { $word .= $1; $inw = 1 }
    elsif ($cmd =~ /\G\n/gc) {
      $split->("\n");
      for my $d (splice @heredocs) {
        pos($cmd) = length $cmd unless $cmd =~ /\G(?:\t*\Q$d\E|.*?\n\t*\Q$d\E)(?:\n|$)/gcs;
      }
    } elsif ($cmd =~ /\G[ \t]+/gc) { $flush->() }
    elsif (!$inw && $cmd =~ /\G#[^\n]*/gc) { }
    elsif ($cmd =~ /\G<<-?\s*([\x27"]?)([\w.-]+)\1/gc) { push @heredocs, $2; $segs[-1]{complex} = 1; $flush->() }
    elsif (!$inw && $cmd =~ /\G2>&1(?=\s|$|[|;&])/gc) { }
    elsif ($cmd =~ /\G(?:&>>?|[<>]+&?)/gc) {
      ($word, $inw) = ("", 0) if $word =~ /^\d+$/;
      $flush->(); $segs[-1]{complex} = $segs[-1]{redir} = 1;
    } elsif ($cmd =~ /\G(&&|\|\||[|;&])/gc) { $split->($1) }
    elsif ($cmd =~ /\G(?:\$\(|[()`])/gc) { $segs[-1]{complex} = 1; $flush->() }
    elsif ($cmd =~ /\G([^\s\x27"\\|;&<>()`#]+|.)/gcs) { $word .= $1; $inw = 1 }
  }
  $flush->();
  @segs = grep { @{$_->{w}} } @segs;

  my ($has_write, $other) = (0, 0);
  for my $s (@segs) {
    my @w = @{$s->{w}};
    my $assigned = 0;
    while (@w && ($w[0] =~ /^[A-Za-z_]\w*=/ || $w[0] eq "env" || $w[0] eq "time")) {
      $assigned = 1 if shift(@w) =~ /^(?!(?:TERM|LANG|NODE_ENV)=)[A-Za-z_]\w*=/;
    }
    $s->{cmd} = $w[0] // "";
    $other = 1 if $s->{cmd} =~ /^(?:cd|pushd)$/;
    next unless $s->{cmd} eq "git";
    shift @w;
    my $targeted = 0;
    while (@w && $w[0] =~ /^-/) {
      my $o = shift @w;
      if ($o =~ /^-[Cc](.*)$/) { $targeted = 1; shift @w unless length $1 }
      elsif ($o =~ /^--(?:git-dir|work-tree)(=|$)/) { $targeted = 1; shift @w unless $1 }
    }
    my $sub = shift(@w) // "";
    if ($sub =~ /^(?:switch|checkout|rebase|merge|pull|reset|cherry-pick|revert|am|restore|push|stash)$/
      && !($sub eq "stash" && @w && $w[0] =~ /^(?:list|show)$/)
      && !($sub eq "rebase" && grep { $_ eq "--show-current-patch" } @w)) {
      $has_write = 1;
      $other = 1 if $targeted || $assigned;
    }
    $s->{plain} = !$s->{complex} && !$targeted && !$assigned;
  }

  exit 0 unless $has_write && ($other || grep { !$_->{plain} || $_->{op} eq "|" || $_->{op} eq "&" } @segs);
  my $verdict = $other ? "other" : "shape";

  my %msg = (
    shape => "Nothing ran. Claude Code sandboxes a Git write combined with other commands, pipes, or redirects, and there Git stops halfway on the skill and settings files Claude Code keeps read-only. Resubmit the Git write as a call of its own with the same arguments: plain git commands, joined by && if needed, with at most a trailing 2>&1. Check its output and the repository state in a separate call.",
    other => "Nothing ran. Claude Code always sandboxes a Git write after cd, with -C, -c, --git-dir, or --work-tree, or with a variable assignment, and there Git stops halfway on files Claude Code keeps read-only. Keep the same repository and arguments: resubmit the authorized Git write as a standalone call with dangerouslyDisableSandbox: true, which still goes through review, or drop the cd, option, or assignment only when the command means the same without it.",
  );
  print encode_json({hookSpecificOutput => {
    hookEventName => "PreToolUse", permissionDecision => "deny", permissionDecisionReason => $msg{$verdict},
  }});
' <<<"$input" 2>/dev/null || exit 0
