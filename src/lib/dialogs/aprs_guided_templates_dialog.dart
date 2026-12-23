import 'package:flutter/material.dart';
import '../aprs/aprs_link_policy.dart';
import '../utils/callsign_input_formatter.dart';

enum AprsGuidedTemplateKind {
  privateMessage,
  positionReport,
  statusUpdate,
  weatherReport,
  assistanceRequest,
  announcement,
}

class AprsGuidedDraft {
  const AprsGuidedDraft(this.kind,{this.destination='',this.message='',this.policy=AprsLinkPolicy.automatic,this.includeLocation=true});
  final AprsGuidedTemplateKind kind;
  final AprsLinkPolicy policy;
  final bool includeLocation;
  final String destination;
  final String message;
}

Future<AprsGuidedDraft?> showAprsGuidedTemplateDialog(
  BuildContext context, {String initialRecipient='',bool lockRecipient=false,AprsLinkPolicy initialPolicy=AprsLinkPolicy.automatic}
) => showDialog<AprsGuidedDraft>(
  context:context,
  builder:(_)=>_AprsGuidedTemplateDialog(initialRecipient:initialRecipient,lockRecipient:lockRecipient,initialPolicy:initialPolicy),
);

class _AprsGuidedTemplateDialog extends StatefulWidget {
  const _AprsGuidedTemplateDialog({required this.initialRecipient,required this.lockRecipient,required this.initialPolicy});
  final String initialRecipient;
  final bool lockRecipient;
  final AprsLinkPolicy initialPolicy;
  @override State<_AprsGuidedTemplateDialog> createState()=>_AprsGuidedTemplateDialogState();
}

class _AprsGuidedTemplateDialogState extends State<_AprsGuidedTemplateDialog> {
  late final TextEditingController _recipient;
  final _message=TextEditingController();
  final _location=TextEditingController();
  final _details=TextEditingController();
  final _conditions=TextEditingController();
  final _temperature=TextEditingController();
  final _wind=TextEditingController();
  AprsGuidedTemplateKind _kind=AprsGuidedTemplateKind.privateMessage;
  late AprsLinkPolicy _policy;
  bool _includeLocation=false;

  @override void initState(){
    super.initState();
    _recipient=TextEditingController(text:widget.initialRecipient);
    _policy=widget.initialPolicy;
    for(final controller in [_recipient,_message,_location,_details,_conditions,_temperature,_wind]){
      controller.addListener(_onFieldChanged);
    }
  }
  void _onFieldChanged(){if(mounted)setState((){});}
  @override void dispose(){
    for(final controller in [_recipient,_message,_location,_details,_conditions,_temperature,_wind]){
      controller.removeListener(_onFieldChanged);
    }
    _recipient.dispose();_message.dispose();_location.dispose();_details.dispose();_conditions.dispose();_temperature.dispose();_wind.dispose();super.dispose();
  }

  bool get _isAction=>_kind==AprsGuidedTemplateKind.positionReport;
  bool get _valid=>switch(_kind){
    AprsGuidedTemplateKind.positionReport=>true,
    AprsGuidedTemplateKind.privateMessage=>_recipient.text.trim().isNotEmpty&&_message.text.trim().isNotEmpty,
    AprsGuidedTemplateKind.statusUpdate=>_message.text.trim().isNotEmpty,
      AprsGuidedTemplateKind.weatherReport => 'Weather: ${_conditions.text.trim()}${_temperature.text.trim().isEmpty ? '' : ' Temperature: ${_temperature.text.trim()}'}${_wind.text.trim().isEmpty ? '' : ' Wind: ${_wind.text.trim()}',
      AprsGuidedTemplateKind.assistanceRequest => 'ASSISTANCE REQUEST: ${_details.text.trim()} Location: ${_location.text.trim()}',
    AprsGuidedTemplateKind.announcement=>_message.text.trim().isNotEmpty,
  };

  AprsGuidedDraft _buildDraft() {
    final destination = _kind == AprsGuidedTemplateKind.announcement
        ? 'BLN1'
        : _recipient.text.trim().toUpperCase();
    final body = switch (_kind) {
      AprsGuidedTemplateKind.privateMessage => _message.text.trim(),
      AprsGuidedTemplateKind.statusUpdate => _message.text.trim(),
      AprsGuidedTemplateKind.weatherReport =>
        'Weather: ${_conditions.text.trim()}'
        '${_temperature.text.trim().isEmpty ? '' : ' Temperature: ${_temperature.text.trim()}'}'
        '${_wind.text.trim().isEmpty ? '' : ' Wind: ${_wind.text.trim()}'}',
      AprsGuidedTemplateKind.assistanceRequest =>
        'ASSISTANCE REQUEST: ${_details.text.trim()} Location: ${_location.text.trim()}',
      AprsGuidedTemplateKind.announcement => _message.text.trim(),
      _ => '',
    };
    return AprsGuidedDraft(
      _kind,
      destination: destination,
      message: body,
      policy: _policy,
      includeLocation: _includeLocation,
    );
  }

  @override Widget build(BuildContext context){
    return AlertDialog(
      title:const Text('Guided APRS templates'),
      content:SizedBox(width:460,child:SingleChildScrollView(child:Column(
        mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          DropdownButtonFormField<AprsGuidedTemplateKind>(
            initialValue:_kind,
            decoration:const InputDecoration(labelText:'What would you like to send?'),
            items:const [
              DropdownMenuItem(value:AprsGuidedTemplateKind.privateMessage,child:Text('Private message')),
              DropdownMenuItem(value:AprsGuidedTemplateKind.positionReport,child:Text('Position report')),
              DropdownMenuItem(value:AprsGuidedTemplateKind.statusUpdate,child:Text('Station status update')),
              DropdownMenuItem(value:AprsGuidedTemplateKind.weatherReport,child:Text('Weather report')),
              DropdownMenuItem(value:AprsGuidedTemplateKind.assistanceRequest,child:Text('Assistance request')),
              DropdownMenuItem(value:AprsGuidedTemplateKind.announcement,child:Text('Announcement / bulletin')),
            ],
            onChanged: (value) {
              if (value == null) {
                return;
              }
              setState(() {
                _kind = value;
                _includeLocation = value == AprsGuidedTemplateKind.statusUpdate;
                if (value == AprsGuidedTemplateKind.announcement &&
                    _recipient.text.isEmpty) {
                  _recipient.text = 'BLN1';
                }
              });
            },
          ),
          const SizedBox(height:12),
          if(_kind!=AprsGuidedTemplateKind.positionReport&&_kind!=AprsGuidedTemplateKind.statusUpdate)
            DropdownButtonFormField<AprsLinkPolicy>(
            initialValue:_policy,
            decoration:const InputDecoration(labelText:'Delivery route'),
            items:const [
              DropdownMenuItem(value:AprsLinkPolicy.automatic,child:Text('Automatic (recommended)')),
              DropdownMenuItem(value:AprsLinkPolicy.rfOnly,child:Text('Radio only')),
              DropdownMenuItem(value:AprsLinkPolicy.internetOnly,child:Text('Internet / APRS-IS only')),
              DropdownMenuItem(value:AprsLinkPolicy.both,child:Text('Radio + Internet')),
            ],
            onChanged: (v) {
          ),
          const SizedBox(height:12),
          if(_kind==AprsGuidedTemplateKind.positionReport)
            const Text('Send a position beacon using your existing APRS beacon route. It uses the configured radio and APRS-IS path.')
          else if(_kind==AprsGuidedTemplateKind.statusUpdate)...[
            const Text('Send a station status packet using your existing APRS beacon route. You can choose whether to include your current position.'),
            TextField(controller:_message,minLines:2,maxLines:5,maxLength:60,decoration:const InputDecoration(labelText:'Station status text',counterText:'')),
            CheckboxListTile(contentPadding:EdgeInsets.zero,value:_includeLocation,title:const Text('Include my current position'),subtitle:const Text('Uses the current GPS fix when one is available.'),onChanged:(v)=>setState(()=>_includeLocation=v??false)),
          ]
          else ...[
            if(_kind!=AprsGuidedTemplateKind.announcement&&_kind!=AprsGuidedTemplateKind.statusUpdate)
              TextField(controller:_recipient,readOnly:widget.lockRecipient,inputFormatters:const [CallsignInputFormatter()],textCapitalization:TextCapitalization.characters,decoration:InputDecoration(labelText:'Recipient callsign',helperText:widget.lockRecipient?'This conversation is already addressed to the selected contact.':null)),
            if(_kind==AprsGuidedTemplateKind.weatherReport)...[
              const Text('Send a readable weather update to a contact. This is an APRS message, not an automatic weather-station telemetry packet.'),
              TextField(controller:_conditions,decoration:const InputDecoration(labelText:'Weather conditions')),
              TextField(controller:_temperature,decoration:const InputDecoration(labelText:'Temperature (optional)')),
              TextField(controller:_wind,decoration:const InputDecoration(labelText:'Wind (optional)')),
            ],
            if(_kind==AprsGuidedTemplateKind.privateMessage)
              CheckboxListTile(contentPadding:EdgeInsets.zero,value:_includeLocation,title:const Text('Include my current position'),subtitle:const Text('Uses the current GPS fix when one is available.'),onChanged:(v)=>setState(()=>_includeLocation=v??false)),
            if(_kind==AprsGuidedTemplateKind.assistanceRequest)...[
              TextField(controller:_location,decoration:const InputDecoration(labelText:'Where is help needed?')),
              TextField(controller:_details,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'What assistance is needed?')),
            ]else if(_kind!=AprsGuidedTemplateKind.weatherReport)
              TextField(controller:_message,minLines:2,maxLines:5,maxLength:_kind==AprsGuidedTemplateKind.statusUpdate?60:null,decoration:InputDecoration(labelText:_kind==AprsGuidedTemplateKind.statusUpdate?'Station status text':'Message',counterText:_kind==AprsGuidedTemplateKind.statusUpdate?'':null)),
            if(_kind==AprsGuidedTemplateKind.announcement)
              const Text('This is addressed as the standard BLN1 APRS bulletin. Keep it brief and appropriate for a shared channel.',style:TextStyle(fontSize:12)),
          ],
        ],
      ))),
      actions:[
        TextButton(onPressed:()=>Navigator.of(context).pop(),child:const Text('Cancel')),
        FilledButton(onPressed:_valid?()=>Navigator.of(context).pop(_isAction?AprsGuidedDraft(_kind,policy:_policy):_buildDraft()):null,child:Text(_kind==AprsGuidedTemplateKind.positionReport?'Send position report':_kind==AprsGuidedTemplateKind.statusUpdate?'Send status update':'Use draft')),
      ],
    );
  }
}
